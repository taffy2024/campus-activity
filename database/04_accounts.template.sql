-- 仅在新建专用账号时运行。遇到已存在账号必须停止，不重置其密码。由 init-db 脚本替换随机口令。
CREATE USER 'campus_app'@'localhost' IDENTIFIED BY '__APP_SECRET__' FAILED_LOGIN_ATTEMPTS 5 PASSWORD_LOCK_TIME 1;
CREATE USER 'campus_report'@'localhost' IDENTIFIED BY '__REPORT_SECRET__';
GRANT SELECT ON campus_activity.* TO 'campus_app'@'localhost';
GRANT INSERT,UPDATE ON campus_activity.activity TO 'campus_app'@'localhost';
GRANT INSERT,UPDATE ON campus_activity.activity_page TO 'campus_app'@'localhost';
GRANT INSERT,UPDATE ON campus_activity.registration TO 'campus_app'@'localhost';
GRANT INSERT,UPDATE ON campus_activity.activity_attachment TO 'campus_app'@'localhost';
GRANT INSERT ON campus_activity.operation_log TO 'campus_app'@'localhost';
GRANT INSERT,UPDATE(last_login_at) ON campus_activity.sys_admin TO 'campus_app'@'localhost';
GRANT SELECT ON campus_activity.v_activity_stat TO 'campus_report'@'localhost';
GRANT SELECT ON campus_activity.v_activity_count_check TO 'campus_report'@'localhost';
