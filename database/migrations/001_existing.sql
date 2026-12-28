-- 现有原版库升级。保留全部表和业务行。仅替换视图与课程存储程序定义。先备份。
USE campus_activity;
SET NAMES utf8mb4;
SET time_zone='+08:00';
SET FOREIGN_KEY_CHECKS=1;
CREATE OR REPLACE VIEW v_activity_public AS
SELECT a.activity_no,
       a.title,
       t.type_name,
       a.summary,
       a.content,
       a.location,
       a.start_time,
       a.end_time,
       a.signup_deadline,
       a.capacity,
       a.registered_count,
       (a.capacity - a.registered_count) AS remaining_slots,
       CASE WHEN a.published_at IS NULL THEN 0 WHEN NOW() >= a.end_time THEN 3 WHEN NOW() >= a.signup_deadline THEN 2 ELSE 1 END AS status,
       CASE CASE WHEN a.published_at IS NULL THEN 0 WHEN NOW() >= a.end_time THEN 3 WHEN NOW() >= a.signup_deadline THEN 2 ELSE 1 END
         WHEN 0 THEN '未发布'
         WHEN 1 THEN '报名中'
         WHEN 2 THEN '已截止'
         WHEN 3 THEN '已结束'
       END AS status_text,
       a.published_at,
       a.live_url
FROM activity a
JOIN activity_type t ON t.type_id = a.type_id
WHERE a.deleted_at IS NULL
  AND a.published_at IS NOT NULL;

CREATE OR REPLACE VIEW v_registration_detail AS
SELECT r.registration_id,
       a.activity_id,
       a.activity_no,
       a.title           AS activity_title,
       r.participant_name,
       r.phone,
       c.college_name,
       r.registered_at,
       r.checkin_status,
       CASE r.checkin_status WHEN 0 THEN '未签到' WHEN 1 THEN '已签到' END AS checkin_text,
       r.checkin_at
FROM registration r
JOIN activity a ON a.activity_id = r.activity_id
JOIN college c  ON c.college_id = r.college_id
WHERE r.deleted_at IS NULL;

CREATE OR REPLACE VIEW v_activity_stat AS
SELECT a.activity_id,
       a.activity_no,
       a.title,
       a.capacity,
       a.registered_count,
       COUNT(r.registration_id)                                        AS actual_registered,
       SUM(CASE WHEN r.checkin_status = 1 THEN 1 ELSE 0 END)           AS checked_in_count,
       ROUND(SUM(CASE WHEN r.checkin_status = 1 THEN 1 ELSE 0 END)
             / NULLIF(COUNT(r.registration_id), 0) * 100, 2)          AS checkin_rate_pct
FROM activity a
LEFT JOIN registration r
       ON r.activity_id = a.activity_id AND r.deleted_at IS NULL
WHERE a.deleted_at IS NULL
GROUP BY a.activity_id, a.activity_no, a.title, a.capacity, a.registered_count;

CREATE OR REPLACE VIEW v_activity_count_check AS
SELECT a.activity_id,
       a.activity_no,
       a.registered_count                                   AS cached_count,
       COUNT(r.registration_id)                             AS actual_count,
       CAST(a.registered_count AS SIGNED) - CAST(COUNT(r.registration_id) AS SIGNED)        AS diff
FROM activity a
LEFT JOIN registration r
       ON r.activity_id = a.activity_id AND r.deleted_at IS NULL
GROUP BY a.activity_id, a.activity_no, a.registered_count
HAVING a.registered_count <> COUNT(r.registration_id);

DROP FUNCTION IF EXISTS fn_activity_remaining_slots;
DROP PROCEDURE IF EXISTS sp_refresh_activity_status;
DROP PROCEDURE IF EXISTS sp_publish_activity;
DROP PROCEDURE IF EXISTS sp_activity_register;
DROP PROCEDURE IF EXISTS sp_activity_checkin;
DELIMITER $$
CREATE FUNCTION fn_activity_remaining_slots(p_activity_id INT UNSIGNED)
RETURNS INT
NOT DETERMINISTIC
READS SQL DATA
BEGIN
  DECLARE v_left INT;
  SELECT CAST(capacity AS SIGNED) - CAST(registered_count AS SIGNED)
    INTO v_left
    FROM activity
   WHERE activity_id = p_activity_id;
  RETURN IFNULL(v_left, 0);
END$$

-- ---------------------------------------------------------------------
-- 过程：批量重算活动状态
-- 状态规则（来自需求分析）：未发布=0；已发布且未过报名截止=1；过截止未结束=2；过结束=3
-- 说明：状态是“时间派生属性”，物化存储；由本过程在定时任务/写操作后统一刷新，
--       保证只有一条写入路径，避免各处口径不一致。
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_refresh_activity_status(
  IN  p_now DATETIME,
  OUT p_changed INT
)
BEGIN
  -- 先算出"状态需要变化"的行数，再执行 UPDATE：
  -- 直接用 ROW_COUNT() 只能拿到"实际被改动的行"，状态本来正确的行不计入，
  -- 演示时容易被误解成"没生效"，因此这里显式统计。
  SELECT COUNT(*) INTO p_changed
    FROM activity
   WHERE deleted_at IS NULL
     AND status <> CASE
                     WHEN published_at IS NULL    THEN 0
                     WHEN p_now >= end_time        THEN 3
                     WHEN p_now >= signup_deadline THEN 2
                     ELSE 1
                   END;

  UPDATE activity
     SET status = CASE
                    WHEN deleted_at IS NOT NULL          THEN status   -- 已逻辑删除的不再改状态
                    WHEN published_at IS NULL            THEN 0        -- 草稿
                    WHEN p_now >= end_time                THEN 3        -- 已结束
                    WHEN p_now >= signup_deadline         THEN 2        -- 已截止
                    ELSE 1                                            -- 报名中
                  END
   WHERE deleted_at IS NULL;
END$$

-- ---------------------------------------------------------------------
-- 过程：发布活动（用例4）
-- 一次事务内完成：校验 → 更新活动状态与发布时间 → 生成/更新宣传页 → 写审计日志
-- 任何一步失败整体回滚，不会出现“已发布但没有宣传页”的半发布状态
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_publish_activity(
  IN  p_activity_id INT UNSIGNED,
  IN  p_admin_id    INT UNSIGNED,
  IN  p_now         DATETIME,
  OUT p_code        INT,
  OUT p_message     VARCHAR(200)
)
proc: BEGIN
  DECLARE v_no       CHAR(8);
  DECLARE v_title    VARCHAR(100);
  DECLARE v_loc      VARCHAR(200);
  DECLARE v_deadline DATETIME;
  DECLARE v_start    DATETIME;
  DECLARE v_end      DATETIME;
  DECLARE v_cap      INT UNSIGNED;
  DECLARE v_count    INT UNSIGNED;
  DECLARE v_deleted  DATETIME;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET p_code = 9, p_message = '发布失败：数据库异常，已回滚';
  END;

  SET p_code = 9, p_message = '未处理的状态';

  START TRANSACTION;

  SELECT activity_no, title, location, signup_deadline, start_time, end_time,
         capacity, registered_count, deleted_at
    INTO v_no, v_title, v_loc, v_deadline, v_start, v_end, v_cap, v_count, v_deleted
    FROM activity
   WHERE activity_id = p_activity_id
     FOR UPDATE;

  IF v_no IS NULL THEN
    ROLLBACK;
    SET p_code = 1, p_message = '活动不存在';
  ELSEIF v_deleted IS NOT NULL THEN
    ROLLBACK;
    SET p_code = 1, p_message = '活动已删除，不能发布';
  ELSEIF v_title IS NULL OR v_loc IS NULL OR v_cap IS NULL OR v_cap = 0 THEN
    ROLLBACK;
    SET p_code = 7, p_message = '活动必填信息不完整，不能发布';
  ELSEIF p_now >= v_deadline THEN
    ROLLBACK;
    SET p_code = 3, p_message = '报名截止时间已到，发布后无法报名，已拒绝发布';
  ELSEIF v_start >= v_end OR v_deadline > v_start THEN
    ROLLBACK;
    SET p_code = 7, p_message = '时间关系不合法，不能发布';
  ELSEIF v_count > v_cap THEN
    ROLLBACK;
    SET p_code = 5, p_message = '已报名人数超过人数上限，不能发布';
  ELSE
    UPDATE activity
       SET published_at = IFNULL(published_at, p_now),
           status = CASE WHEN p_now >= v_end THEN 3
                         WHEN p_now >= v_deadline THEN 2
                         ELSE 1 END,
           version = version + 1
     WHERE activity_id = p_activity_id;

    INSERT INTO activity_page (activity_id, page_url, qr_image_url,
                               render_status, render_version, generated_at)
    VALUES (p_activity_id,
            CONCAT('/act/', v_no),
            CONCAT('/qr/', v_no, '.png'),
            1, 1, p_now)
    ON DUPLICATE KEY UPDATE
            page_url       = VALUES(page_url),
            qr_image_url   = VALUES(qr_image_url),
            render_status  = 1,
            render_version = render_version + 1,
            generated_at   = p_now;

    INSERT INTO operation_log (admin_id, action_code, target_type, target_id, detail, created_at)
    VALUES (p_admin_id, 'PUBLISH_ACTIVITY', 'activity', p_activity_id,
            JSON_OBJECT('activity_no', v_no, 'published_at', p_now), p_now);

    COMMIT;
    SET p_code = 0, p_message = '发布成功';
  END IF;
END$$

-- ---------------------------------------------------------------------
-- 过程：活动报名（用例8 的核心）
-- 并发控制：先对活动行加排他锁（SELECT ... FOR UPDATE），把同一活动的报名串行化，
--           再“查名额 → 插记录 → 计数+1”，三步在同一事务内完成，杜绝超卖；
--           唯一索引 (activity_id, phone, active_flag) 兜底重复报名。
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_activity_register(
  IN  p_activity_no   CHAR(8),
  IN  p_name          VARCHAR(50),
  IN  p_phone         CHAR(11),
  IN  p_college_id    SMALLINT UNSIGNED,
  IN  p_client_ip     VARCHAR(45),
  OUT p_code          INT,
  OUT p_message       VARCHAR(200),
  OUT p_registration_id BIGINT UNSIGNED
)
proc: BEGIN
  DECLARE v_activity_id INT UNSIGNED;
  DECLARE v_capacity    INT UNSIGNED;
  DECLARE v_count       INT UNSIGNED;
  DECLARE v_status      TINYINT UNSIGNED;
  DECLARE v_deadline    DATETIME;
  DECLARE v_start       DATETIME;
  DECLARE v_end         DATETIME;
  DECLARE v_deleted     DATETIME;
  DECLARE v_college     SMALLINT UNSIGNED;
  DECLARE v_now         DATETIME;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET p_code = 9, p_message = '报名失败：数据库异常，已回滚', p_registration_id = NULL;
  END;

  SET p_code = 9, p_message = '未处理的状态', p_registration_id = NULL;
  SET v_now = NOW();

  -- 参数校验（应用层也要校验，数据库层做最后一道防线）
  IF p_name IS NULL OR CHAR_LENGTH(TRIM(p_name)) = 0 OR CHAR_LENGTH(p_name) > 50 THEN
    SET p_code = 7, p_message = '姓名不能为空且不超过 50 个字符';
  ELSEIF p_phone IS NULL OR p_phone NOT REGEXP '^1[3-9][0-9]{9}$' THEN
    SET p_code = 7, p_message = '手机号格式不正确';
  ELSE
    SELECT college_id INTO v_college FROM college WHERE college_id = p_college_id AND is_enabled = 1;
    IF v_college IS NULL THEN
      SET p_code = 7, p_message = '学院不存在或已停用';
    ELSE
      START TRANSACTION;

      SELECT activity_id, capacity, registered_count, status,
             signup_deadline, start_time, end_time, deleted_at
        INTO v_activity_id, v_capacity, v_count, v_status,
             v_deadline, v_start, v_end, v_deleted
        FROM activity
       WHERE activity_no = p_activity_no
         FOR UPDATE;

      IF v_activity_id IS NULL OR v_deleted IS NOT NULL THEN
        ROLLBACK;
        SET p_code = 1, p_message = '活动不存在或已删除';
      ELSEIF v_status = 0 THEN
        ROLLBACK;
        SET p_code = 2, p_message = '活动尚未发布，不能报名';
      ELSEIF v_now >= v_deadline THEN
        ROLLBACK;
        SET p_code = 3, p_message = '报名已截止';
      ELSEIF v_now >= v_end THEN
        ROLLBACK;
        SET p_code = 4, p_message = '活动已结束';
      ELSEIF v_count >= v_capacity THEN
        ROLLBACK;
        SET p_code = 5, p_message = '名额已满';
      ELSE
        BEGIN
          DECLARE EXIT HANDLER FOR 1062
          BEGIN
            ROLLBACK;
            SET p_code = 6,
                p_message = '该手机号已报名本活动，请勿重复报名',
                p_registration_id = NULL;
          END;

          INSERT INTO registration (activity_id, participant_name, phone,
                                    college_id, registered_at, client_ip)
          VALUES (v_activity_id, TRIM(p_name), p_phone,
                  p_college_id, v_now, p_client_ip);

          SET p_registration_id = LAST_INSERT_ID();

          UPDATE activity
             SET registered_count = registered_count + 1
           WHERE activity_id = v_activity_id;

          COMMIT;
          SET p_code = 0, p_message = '报名成功';
        END;
      END IF;
    END IF;
  END IF;
END$$

-- ---------------------------------------------------------------------
-- 过程：活动签到（用例10）
-- 规则：必须已报名；不能重复签到；只能在签到时段内（活动开始前 30 分钟 ~ 活动结束）
-- 并发：对报名行加排他锁，两人同时提交同一手机号时只有一个能成功
-- ---------------------------------------------------------------------
CREATE PROCEDURE sp_activity_checkin(
  IN  p_activity_no CHAR(8),
  IN  p_phone       CHAR(11),
  IN  p_lat         DECIMAL(10,7),
  IN  p_lng         DECIMAL(10,7),
  IN  p_now         DATETIME,
  OUT p_code        INT,
  OUT p_message     VARCHAR(200)
)
proc: BEGIN
  DECLARE v_reg_id   BIGINT UNSIGNED;
  DECLARE v_checked  TINYINT UNSIGNED;
  DECLARE v_start    DATETIME;
  DECLARE v_end      DATETIME;
  DECLARE v_deleted  DATETIME;

  DECLARE EXIT HANDLER FOR SQLEXCEPTION
  BEGIN
    ROLLBACK;
    SET p_code = 9, p_message = '签到失败：数据库异常，已回滚';
  END;

  SET p_code = 9, p_message = '未处理的状态';

  START TRANSACTION;

  SELECT r.registration_id, r.checkin_status, a.start_time, a.end_time, a.deleted_at
    INTO v_reg_id, v_checked, v_start, v_end, v_deleted
    FROM registration r
    JOIN activity a ON a.activity_id = r.activity_id
   WHERE a.activity_no = p_activity_no
     AND r.phone = p_phone
     AND r.deleted_at IS NULL
     FOR UPDATE;

  IF v_reg_id IS NULL OR v_deleted IS NOT NULL THEN
    ROLLBACK;
    SET p_code = 1, p_message = '未查询到该活动的报名记录';
  ELSEIF v_checked = 1 THEN
    ROLLBACK;
    SET p_code = 8, p_message = '请勿重复签到';
  ELSEIF p_now < DATE_SUB(v_start, INTERVAL 30 MINUTE) OR p_now >= v_end THEN
    ROLLBACK;
    SET p_code = 3, p_message = '当前不在签到时段内';
  ELSE
    UPDATE registration
       SET checkin_status = 1,
           checkin_at     = p_now,
           checkin_lat    = p_lat,
           checkin_lng    = p_lng
     WHERE registration_id = v_reg_id;

    COMMIT;
    SET p_code = 0, p_message = '签到成功';
  END IF;
END$$

DELIMITER ;
UPDATE activity_page p JOIN activity a USING(activity_id) SET p.valid_from=IF(a.published_at<a.signup_deadline,a.published_at,NULL),p.valid_to=a.signup_deadline,p.qr_image_url=CONCAT('/api/public/activities/',a.activity_no,'/qr') WHERE p.valid_from IS NULL AND p.valid_to IS NULL;
