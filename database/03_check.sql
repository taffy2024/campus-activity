USE campus_activity;
SELECT TABLE_TYPE, COUNT(*) objects FROM information_schema.tables WHERE table_schema=DATABASE() GROUP BY TABLE_TYPE;
SELECT routine_type,COUNT(*) objects FROM information_schema.routines WHERE routine_schema=DATABASE() GROUP BY routine_type;
SELECT * FROM v_activity_count_check;
SELECT COUNT(*) orphan_rows FROM registration r LEFT JOIN activity a USING(activity_id) WHERE a.activity_id IS NULL;
SELECT COUNT(*) invalid_active_hashes FROM sys_admin WHERE status=1 AND deleted_at IS NULL AND password_hash NOT REGEXP '^[$]2[aby][$][0-9]{2}[$][./A-Za-z0-9]{53}$';
SELECT @@session.foreign_key_checks,@@session.time_zone;
