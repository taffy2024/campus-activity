-- 每次显式执行新增一组独立的八个活动，全程单事务，发生编号冲突会整体失败。
USE campus_activity;
SET NAMES utf8mb4;
SET time_zone='+08:00';
START TRANSACTION;
SET @prefix=UPPER(LEFT(REPLACE(UUID(),'-',''),7)), @now=NOW();
SET @admin=(SELECT MIN(admin_id) FROM sys_admin WHERE status=1 AND deleted_at IS NULL);
INSERT INTO activity(activity_no,title,type_id,summary,content,location,start_time,end_time,signup_deadline,capacity,registered_count,status,published_at,created_by,deleted_at,live_url)
SELECT CONCAT(@prefix,n),title,typ,summary,'请按时到场，入场后扫描现场动态二维码完成签到。','南校区 · 图书馆报告厅',
TIMESTAMPADD(HOUR,startH,@now),TIMESTAMPADD(HOUR,endH,@now),TIMESTAMPADD(HOUR,deadlineH,@now),cap,0,st,IF(n=1,NULL,@now-INTERVAL 8 DAY),@admin,IF(n=8,@now,NULL),IF(n=2,'https://example.org/',NULL)
FROM (
 SELECT 1 n,'大学生科研入门工作坊' title,1 typ,'草稿 · 面向本科生的研究方法交流。' summary,50 startH,53 endH,24 deadlineH,45 cap,0 st
 UNION ALL SELECT 2,'人工智能前沿公开讲座',1,'面向全校开放的 AI 前沿讲座，含现场问答。',48,50,30,80,1
 UNION ALL SELECT 3,'简历门诊与模拟面试',3,'小班咨询，仅余一个预约名额。',25,27,12,2,1
 UNION ALL SELECT 4,'校园招聘宣讲会',2,'现场交流与岗位答疑，席位已满。',24,26,10,1,1
 UNION ALL SELECT 5,'数学建模经验交流',1,'名单已确定，请报名同学按时到场。',6,9,-1,25,2
 UNION ALL SELECT 6,'开放实验室现场签到',4,'签到演示场。测试号码由脚本生成。',0,4,-1,30,2
 UNION ALL SELECT 7,'新生学业规划分享会',1,'已结束的活动，用于回顾历史签到。',-26,-24,-48,50,3
 UNION ALL SELECT 8,'社团开放日（归档示例）',4,'逻辑删除后的历史记录。',-26,-24,-48,20,3) examples;
INSERT INTO activity_page(activity_id,page_url,qr_image_url,valid_from,valid_to)
SELECT activity_id,CONCAT('/act/',activity_no),CONCAT('/api/public/activities/',activity_no,'/qr'),published_at,signup_deadline FROM activity WHERE activity_no IN (CONCAT(@prefix,1),CONCAT(@prefix,2),CONCAT(@prefix,3),CONCAT(@prefix,4),CONCAT(@prefix,5),CONCAT(@prefix,6),CONCAT(@prefix,7),CONCAT(@prefix,8)) AND published_at IS NOT NULL;
INSERT INTO registration(activity_id,participant_name,phone,college_id,registered_at,checkin_status,checkin_at)
SELECT a.activity_id,CONCAT('演示参与人',x.idx),CONCAT('199',LPAD(x.idx,8,'0')),x.idx,LEAST(@now,a.signup_deadline)-INTERVAL 1 HOUR,x.checked,IF(x.checked=1,a.start_time,NULL)
FROM (SELECT 3 n,1 idx,0 checked UNION ALL SELECT 4,1,0 UNION ALL SELECT 6,1,0 UNION ALL SELECT 6,2,0 UNION ALL SELECT 6,3,1 UNION ALL SELECT 7,1,1 UNION ALL SELECT 8,1,0) x
JOIN activity a ON a.activity_no=CONCAT(@prefix,x.n);
UPDATE activity a SET registered_count=(SELECT COUNT(*) FROM registration r WHERE r.activity_id=a.activity_id AND r.deleted_at IS NULL) WHERE activity_no IN (CONCAT(@prefix,1),CONCAT(@prefix,2),CONCAT(@prefix,3),CONCAT(@prefix,4),CONCAT(@prefix,5),CONCAT(@prefix,6),CONCAT(@prefix,7),CONCAT(@prefix,8));
COMMIT;
SELECT CONCAT(@prefix,6) AS checkin_activity,CONCAT('199',LPAD(1,8,'0')) AS fictional_phone;
