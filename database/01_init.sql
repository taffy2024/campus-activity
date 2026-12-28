-- MySQL 8.0.19+；新库初始化，原始破坏性脚本仅在 original 中归档。
-- 仅限新库。库名已存在即报错，请使用 mysql 批处理，禁止 --force。
SET NAMES utf8mb4;
SET time_zone='+08:00';
SET FOREIGN_KEY_CHECKS=1;
CREATE DATABASE campus_activity CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE campus_activity;
CREATE TABLE sys_role (
  role_id     TINYINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '角色主键，代理键',
  role_code   VARCHAR(20)      NOT NULL                COMMENT '角色编码，程序判断用（如 ACTIVITY_ADMIN）',
  role_name   VARCHAR(30)      NOT NULL                COMMENT '角色名称，界面展示用',
  description VARCHAR(200)         NULL                COMMENT '角色职责说明',
  created_at  DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (role_id),
  UNIQUE KEY uk_sys_role_code (role_code)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='角色字典表：决定管理员能看到/操作哪些数据';


CREATE TABLE activity_type (
  type_id     TINYINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '类型主键',
  type_code   VARCHAR(20)      NOT NULL                COMMENT '类型编码（LECTURE/BRIEFING/CAREER/OTHER）',
  type_name   VARCHAR(30)      NOT NULL                COMMENT '类型名称（讲座/宣讲会/就业指导会/其他）',
  sort_no     SMALLINT UNSIGNED NOT NULL DEFAULT 100  COMMENT '列表排序序号，越小越靠前',
  is_enabled  TINYINT UNSIGNED  NOT NULL DEFAULT 1     COMMENT '是否启用：1 启用，0 停用（停用后历史活动仍可显示）',
  created_at  DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (type_id),
  UNIQUE KEY uk_activity_type_code (type_code),
  UNIQUE KEY uk_activity_type_name (type_name),
  CONSTRAINT ck_activity_type_enabled CHECK (is_enabled IN (0,1))
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动类型字典表（题目中的“类型”是多选一，属字典属性）';


CREATE TABLE college (
  college_id   SMALLINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '学院主键',
  college_code VARCHAR(10)       NOT NULL                COMMENT '学院编码（教务系统口径，如 01）',
  college_name VARCHAR(50)       NOT NULL                COMMENT '学院名称',
  is_enabled   TINYINT UNSIGNED  NOT NULL DEFAULT 1      COMMENT '是否启用：1 启用，0 停用',
  sort_no      SMALLINT UNSIGNED NOT NULL DEFAULT 100    COMMENT '排序序号',
  created_at   DATETIME          NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  PRIMARY KEY (college_id),
  UNIQUE KEY uk_college_code (college_code),
  UNIQUE KEY uk_college_name (college_name),
  CONSTRAINT ck_college_enabled CHECK (is_enabled IN (0,1))
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='学院字典表：报名的“学院”字段引用本表，避免重复录入与写法不一致';


CREATE TABLE sys_admin (
  admin_id         INT UNSIGNED     NOT NULL AUTO_INCREMENT COMMENT '管理员主键',
  username         VARCHAR(50)      NOT NULL                COMMENT '登录账号，唯一',
  password_hash    VARCHAR(100)     NOT NULL                COMMENT '密码哈希（bcrypt，含盐），严禁存明文',
  password_algo    VARCHAR(20)      NOT NULL DEFAULT 'bcrypt' COMMENT '哈希算法标识，便于后续升级',
  real_name        VARCHAR(50)      NOT NULL                COMMENT '姓名',
  role_id          TINYINT UNSIGNED NOT NULL                COMMENT '角色，引用 sys_role',
  phone            CHAR(11)             NULL                COMMENT '联系电话',
  email            VARCHAR(100)         NULL                COMMENT '邮箱',
  status           TINYINT UNSIGNED NOT NULL DEFAULT 1      COMMENT '账号状态：1 正常，0 停用',
  last_login_at    DATETIME             NULL                COMMENT '最近登录时间',
  last_login_ip    VARCHAR(45)          NULL                COMMENT '最近登录 IP（兼容 IPv6 长度 45）',
  login_fail_count TINYINT UNSIGNED NOT NULL DEFAULT 0      COMMENT '连续登录失败次数，用于锁定策略',
  locked_until     DATETIME             NULL                COMMENT '锁定截止时间，NULL 表示未锁定',
  created_at       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  deleted_at       DATETIME             NULL                COMMENT '逻辑删除时间，NULL 表示未删除',
  PRIMARY KEY (admin_id),
  UNIQUE KEY uk_admin_username (username),
  KEY idx_admin_role (role_id),
  CONSTRAINT fk_admin_role FOREIGN KEY (role_id) REFERENCES sys_role (role_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_admin_status CHECK (status IN (0,1))
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动管理员账号表（系统正式用户仅此一类）';


CREATE TABLE activity (
  activity_id      INT UNSIGNED     NOT NULL AUTO_INCREMENT COMMENT '活动主键，内部使用',
  activity_no      CHAR(8)          NOT NULL                COMMENT '对外公开编号（报名链接/二维码用），全局唯一',
  title            VARCHAR(100)     NOT NULL                COMMENT '活动名称',
  type_id          TINYINT UNSIGNED NOT NULL                COMMENT '活动类型，引用 activity_type',
  summary          VARCHAR(500)         NULL                COMMENT '活动简介（宣传页摘要）',
  content          TEXT                 NULL                COMMENT '活动详情（长文本）',
  location         VARCHAR(200)     NOT NULL                COMMENT '活动地点',
  start_time       DATETIME         NOT NULL                COMMENT '开始时间',
  end_time         DATETIME         NOT NULL                COMMENT '结束时间',
  signup_deadline  DATETIME         NOT NULL                COMMENT '报名截止时间',
  capacity         INT UNSIGNED     NOT NULL                COMMENT '报名人数上限',
  registered_count INT UNSIGNED     NOT NULL DEFAULT 0      COMMENT '已报名人数（受控冗余，与 registration 有效行数一致）',
  status           TINYINT UNSIGNED NOT NULL DEFAULT 0      COMMENT '状态：0 未发布，1 报名中，2 已截止，3 已结束',
  live_url         VARCHAR(500)         NULL                COMMENT '直播链接（可选功能）',
  version          INT UNSIGNED     NOT NULL DEFAULT 0      COMMENT '乐观锁版本号，防止并发覆盖编辑',
  published_at     DATETIME             NULL                COMMENT '首次发布时间，NULL 表示从未发布',
  created_by       INT UNSIGNED     NOT NULL                COMMENT '创建人，引用 sys_admin',
  created_at       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at       DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  deleted_at       DATETIME             NULL                COMMENT '逻辑删除时间，NULL 表示未删除（用例6要求逻辑删除）',
  PRIMARY KEY (activity_id),
  UNIQUE KEY uk_activity_no (activity_no),
  KEY idx_activity_status_deadline (status, signup_deadline),
  KEY idx_activity_type_status_start (type_id, status, start_time),
  KEY idx_activity_start_time (start_time),
  KEY idx_activity_created_by (created_by),
  KEY idx_activity_deleted (deleted_at),
  CONSTRAINT fk_activity_type FOREIGN KEY (type_id) REFERENCES activity_type (type_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_activity_admin FOREIGN KEY (created_by) REFERENCES sys_admin (admin_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_activity_time_order   CHECK (start_time < end_time),
  CONSTRAINT ck_activity_deadline     CHECK (signup_deadline <= start_time),
  CONSTRAINT ck_activity_capacity     CHECK (capacity > 0),
  CONSTRAINT ck_activity_count        CHECK (registered_count <= capacity),
  CONSTRAINT ck_activity_status       CHECK (status BETWEEN 0 AND 3)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动主表：活动的全部基本信息与状态';


CREATE TABLE activity_page (
  page_id        INT UNSIGNED     NOT NULL AUTO_INCREMENT COMMENT '宣传页主键',
  activity_id    INT UNSIGNED     NOT NULL                COMMENT '所属活动，引用 activity',
  page_url       VARCHAR(255)     NOT NULL                COMMENT '宣传页访问地址',
  qr_image_url   VARCHAR(255)         NULL                COMMENT '报名二维码图片地址',
  render_status  TINYINT UNSIGNED NOT NULL DEFAULT 1      COMMENT '页面状态：1 已生成，2 待刷新，3 生成失败',
  render_version INT UNSIGNED     NOT NULL DEFAULT 1      COMMENT '渲染版本号，每次重新生成 +1',
  valid_from     DATETIME             NULL                COMMENT '宣传页生效时间（可选功能：时效控制）',
  valid_to       DATETIME             NULL                COMMENT '宣传页失效时间（可选功能：时效控制）',
  generated_at   DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '最近一次生成时间',
  updated_at     DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  PRIMARY KEY (page_id),
  UNIQUE KEY uk_page_activity (activity_id),
  CONSTRAINT fk_page_activity FOREIGN KEY (activity_id) REFERENCES activity (activity_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT ck_page_render_status CHECK (render_status IN (1,2,3)),
  CONSTRAINT ck_page_valid_range CHECK (valid_to IS NULL OR valid_from IS NULL OR valid_from < valid_to)
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动宣传页表：1 活动至多 1 个宣传页，发布时与活动同事务写入';


CREATE TABLE registration (
  registration_id  BIGINT UNSIGNED NOT NULL AUTO_INCREMENT COMMENT '报名记录主键',
  activity_id      INT UNSIGNED    NOT NULL                COMMENT '所属活动，引用 activity',
  participant_name VARCHAR(50)     NOT NULL                COMMENT '报名人姓名（本次填写）',
  phone            CHAR(11)        NOT NULL                COMMENT '手机号，11 位定长；匿名场景下的判重键',
  college_id       SMALLINT UNSIGNED NOT NULL              COMMENT '学院，引用 college',
  registered_at    DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '报名时间',
  checkin_status   TINYINT UNSIGNED NOT NULL DEFAULT 0     COMMENT '签到状态：0 未签到，1 已签到',
  checkin_at       DATETIME            NULL                COMMENT '签到时间，未签到为 NULL',
  checkin_lat      DECIMAL(10,7)       NULL                COMMENT '签到纬度（精确签到用，WGS84）',
  checkin_lng      DECIMAL(10,7)       NULL                COMMENT '签到经度（精确签到用，WGS84）',
  client_ip        VARCHAR(45)         NULL                COMMENT '提交报名时的客户端 IP，用于风控与追溯',
  user_agent       VARCHAR(255)        NULL                COMMENT '客户端 UA 摘要，用于排查异常提交',
  deleted_at       DATETIME            NULL                COMMENT '逻辑作废时间，NULL 表示有效',
  created_at       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '创建时间',
  updated_at       DATETIME        NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP COMMENT '更新时间',
  active_flag      TINYINT GENERATED ALWAYS AS (IF(deleted_at IS NULL, 1, NULL)) VIRTUAL
                   COMMENT '生成列：有效记录为 1，作废为 NULL，用于构造“部分唯一索引”',
  PRIMARY KEY (registration_id),
  UNIQUE KEY uk_reg_activity_phone (activity_id, phone, active_flag),
  KEY idx_reg_activity_time (activity_id, registered_at),
  KEY idx_reg_phone (phone),
  KEY idx_reg_checkin (activity_id, checkin_status),
  KEY idx_reg_college (college_id),
  CONSTRAINT fk_reg_activity FOREIGN KEY (activity_id) REFERENCES activity (activity_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT fk_reg_college FOREIGN KEY (college_id) REFERENCES college (college_id)
    ON UPDATE CASCADE ON DELETE RESTRICT,
  CONSTRAINT ck_reg_phone CHECK (phone REGEXP '^1[3-9][0-9]{9}$'),
  CONSTRAINT ck_reg_checkin_status CHECK (checkin_status IN (0,1)),
  CONSTRAINT ck_reg_checkin_time CHECK (
    (checkin_status = 0 AND checkin_at IS NULL AND checkin_lat IS NULL AND checkin_lng IS NULL)
    OR
    (checkin_status = 1 AND checkin_at IS NOT NULL)
  )
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动报名记录表：一条记录 = 一次有效报名，签到状态内联';


CREATE TABLE activity_attachment (
  attachment_id INT UNSIGNED     NOT NULL AUTO_INCREMENT COMMENT '附件主键',
  activity_id   INT UNSIGNED     NOT NULL                COMMENT '所属活动，引用 activity',
  file_name     VARCHAR(200)     NOT NULL                COMMENT '原始文件名',
  file_url      VARCHAR(500)     NOT NULL                COMMENT '访问地址（对象存储 URL 或相对路径）',
  file_size     BIGINT UNSIGNED      NULL                COMMENT '文件大小（字节）',
  mime_type     VARCHAR(100)         NULL                COMMENT 'MIME 类型，如 application/pdf',
  uploaded_by   INT UNSIGNED     NOT NULL                COMMENT '上传人，引用 sys_admin',
  uploaded_at   DATETIME         NOT NULL DEFAULT CURRENT_TIMESTAMP COMMENT '上传时间',
  deleted_at    DATETIME             NULL                COMMENT '逻辑删除时间',
  PRIMARY KEY (attachment_id),
  KEY idx_attachment_activity (activity_id),
  KEY idx_attachment_admin (uploaded_by),
  CONSTRAINT fk_attachment_activity FOREIGN KEY (activity_id) REFERENCES activity (activity_id)
    ON UPDATE CASCADE ON DELETE CASCADE,
  CONSTRAINT fk_attachment_admin FOREIGN KEY (uploaded_by) REFERENCES sys_admin (admin_id)
    ON UPDATE CASCADE ON DELETE RESTRICT
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='活动附件元数据表（可选功能）';


CREATE TABLE operation_log (
  log_id      BIGINT UNSIGNED  NOT NULL AUTO_INCREMENT COMMENT '日志主键',
  admin_id    INT UNSIGNED         NULL                COMMENT '操作人，NULL 表示匿名或系统任务',
  action_code VARCHAR(30)      NOT NULL                COMMENT '动作编码：CREATE_ACTIVITY/PUBLISH_ACTIVITY/DELETE_ACTIVITY/VIEW_REGISTRATION/CHECKIN 等',
  target_type VARCHAR(20)          NULL                COMMENT '目标对象类型：activity/registration/admin',
  target_id   BIGINT UNSIGNED      NULL                COMMENT '目标对象主键',
  detail      JSON                 NULL                COMMENT '动作详情（变更前后字段等），JSON 便于扩展',
  client_ip   VARCHAR(45)          NULL                COMMENT '客户端 IP',
  created_at  DATETIME(3)      NOT NULL DEFAULT CURRENT_TIMESTAMP(3) COMMENT '发生时间，毫秒精度便于排序',
  PRIMARY KEY (log_id),
  KEY idx_log_admin_time (admin_id, created_at),
  KEY idx_log_target (target_type, target_id),
  KEY idx_log_action_time (action_code, created_at),
  CONSTRAINT fk_log_admin FOREIGN KEY (admin_id) REFERENCES sys_admin (admin_id)
    ON UPDATE CASCADE ON DELETE SET NULL
) ENGINE=InnoDB
  DEFAULT CHARSET=utf8mb4
  COLLATE=utf8mb4_0900_ai_ci
  COMMENT='管理员操作审计日志表';


CREATE VIEW v_activity_public AS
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


CREATE VIEW v_registration_detail AS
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


CREATE VIEW v_activity_stat AS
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


CREATE VIEW v_activity_count_check AS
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
INSERT INTO sys_role (role_id, role_code, role_name, description) VALUES
  (1, 'ACTIVITY_ADMIN', '活动管理员', '创建/编辑/删除/发布活动，查看报名记录与签到情况'),
  (2, 'SUPER_ADMIN',    '系统管理员', '在活动管理员基础上可维护字典与账号')
ON DUPLICATE KEY UPDATE role_name = VALUES(role_name), description = VALUES(description);

-- ---------------------------------------------------------------------
-- 2) 活动类型字典
-- ---------------------------------------------------------------------
INSERT INTO activity_type (type_id, type_code, type_name, sort_no) VALUES
  (1, 'LECTURE',  '讲座',       10),
  (2, 'BRIEFING', '宣讲会',     20),
  (3, 'CAREER',   '就业指导会', 30),
  (4, 'OTHER',    '其他',       90)
ON DUPLICATE KEY UPDATE type_name = VALUES(type_name), sort_no = VALUES(sort_no);

-- ---------------------------------------------------------------------
-- 3) 学院字典（示例数据，正式上线按教务口径替换）
-- ---------------------------------------------------------------------
INSERT INTO college (college_id, college_code, college_name, sort_no) VALUES
  (1,  '01', '通信工程学院',           10),
  (2,  '02', '电子工程学院',           20),
  (3,  '03', '计算机科学与技术学院',   30),
  (4,  '04', '网络与信息安全学院',     40),
  (5,  '05', '经济与管理学院',         50),
  (6,  '06', '人文学院',               60),
  (7,  '07', '物理与光电工程学院',     70),
  (8,  '08', '数学与统计学院',         80)
ON DUPLICATE KEY UPDATE college_name = VALUES(college_name), sort_no = VALUES(sort_no);

-- ---------------------------------------------------------------------

