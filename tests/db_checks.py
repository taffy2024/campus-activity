"""专用本地验收实例的数据库验证。QA_DBA_FILE 指向 DBA 的临时 client.cnf，QA_REPORT_FILE 指向报表账号文件。"""

def fixturePhone(group, digit=''):
    return f'199{group:07d}{digit}'

import sys,os,subprocess,shutil,tempfile,json,time,uuid
from pathlib import Path
from acceptance import Client,config,ROOT,now,iso,timedelta
import contextlib
def main():
    c=config()
    exe=os.environ.get('MYSQL_CLIENT') or shutil.which('mysql') or str(next(Path(os.environ['ProgramFiles']).glob('MySQL/MySQL Server */bin/mysql.exe')))
    results=[]
    def sql(q,cnf=None,ok=True):
        opt=Path(cnf or os.environ['QA_DBA_FILE']).resolve()
        with tempfile.TemporaryDirectory() as tmp:
            shutil.copy2(opt,Path(tmp)/'client.cnf')
            r=subprocess.run([exe,'--defaults-extra-file=client.cnf','--default-character-set=utf8mb4','-BN','campus_activity'],cwd=tmp,input=q.encode(),capture_output=True)
        if ok and r.returncode:raise AssertionError(r.stderr.decode('utf8','replace')[-500:])
        return r.returncode,r.stdout.decode('utf8').strip(),r.stderr.decode('utf8','replace')
    def check(name,condition,note):
        assert condition,(name,note)
        results.append({'case':name,'observed':note,'result':'PASS'})
    adm=Client();cred={'username':c['DEMO_ADMIN_NAME'],'password':c['DEMO_ADMIN_PASSWORD']}
    assert adm.call('POST','/api/admin/auth/login',cred,'form')[0]==200
    counts=sql("SELECT table_type,COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() GROUP BY table_type; SELECT routine_type,COUNT(*) FROM information_schema.routines WHERE routine_schema=DATABASE() GROUP BY routine_type;")[1]
    check('DB 对象数',all(x in counts for x in ['BASE TABLE\t9','VIEW\t4','PROCEDURE\t4','FUNCTION\t1']),counts)
    admin=sql("SELECT admin_id FROM sys_admin WHERE username='"+c['DEMO_ADMIN_NAME']+"'")[1]
    seq=uuid.uuid4().hex[:8];f=dict(title='数据库验收 '+seq,typeId=1,summary='仅用于隔离验收',location='报告厅',startTime=iso(now()+timedelta(hours=3)),endTime=iso(now()+timedelta(hours=4)),signupDeadline=iso(now()+timedelta(hours=2)),capacity=3)
    _,d=adm.call('POST','/api/admin/activities',f);a=d['data'];i=a['id'];no=a['activityNo'];phone=fixturePhone(5,1)
    adm.call('POST',f'/api/admin/activities/{i}/publish')
    reg="INSERT INTO registration(activity_id,participant_name,phone,college_id) VALUES("+str(i)+",'验收','"+fixturePhone(5,1)+"',1);"
    def rejected(name,q,code):
        rc,_,err=sql(q,ok=False);check(name,rc and str(code) in err,'MySQL '+str(code))
    rejected('DB 主键',f"INSERT INTO activity_type SELECT * FROM activity_type WHERE type_id=1",1062)
    rejected('DB 外键',reg.replace(',1);',',65534);'),1452)
    rejected('DB CHECK',f'UPDATE activity SET capacity=0 WHERE activity_id={i}',3819)
    rejected('DB 唯一约束','START TRANSACTION;'+reg+reg,1062)
    diff=sql('START TRANSACTION;'+reg+f'SELECT diff FROM v_activity_count_check WHERE activity_id={i}; ROLLBACK;')[1]
    check('DB 负向计数差',diff=='-1',diff)
    trigger='qa_count_'+seq
    sql(f"DELIMITER $$\nCREATE TRIGGER {trigger} BEFORE UPDATE ON activity FOR EACH ROW BEGIN IF NEW.activity_id={i} AND NEW.registered_count>OLD.registered_count THEN SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT='QA rollback'; END IF; END$$\nDELIMITER ;")
    try:
        rc,_=Client().call('POST',f'/api/public/activities/{no}/register',dict(name='回滚验收',phone=phone,collegeId=1))
        n=sql(f'SELECT registered_count,(SELECT COUNT(*) FROM registration WHERE activity_id={i}) FROM activity WHERE activity_id={i}')[1]
        check('REG 插入后计数写入故障，事务回滚',rc==503 and n=='0\t0',f'HTTP {rc}, cached / rows = {n}')
    finally:sql(f'DROP TRIGGER {trigger};')
    usr='qa_'+seq
    sql(f"INSERT INTO sys_admin(username,password_hash,role_id,real_name) SELECT '{usr}',password_hash,role_id,'验收管理员' FROM sys_admin WHERE admin_id={admin}")
    session=Client();assert session.call('POST','/api/admin/auth/login',{**cred,'username':usr},'form')[0]==200
    for state,change in [('停用','status=0'),('逻辑删除','status=1,deleted_at=NOW()')]:
        sql(f"UPDATE sys_admin SET {change} WHERE username='{usr}'")
        check('AUTH '+state+'旧会话',session.call('GET','/api/admin/auth/me')[0]==403,'HTTP 403')
        check('AUTH '+state+'登录',Client().call('POST','/api/admin/auth/login',{**cred,'username':usr},'form')[0]==401,'HTTP 401')
    cnf=os.environ['QA_REPORT_FILE']
    for query,name in [('SELECT password_hash FROM sys_admin','密码哈希'),('SELECT phone FROM registration','报名手机号')]:
        rc,_,err=sql(query,cnf,False);check('DB 报表禁止读取'+name,rc!=0 and '1142' in err,'MySQL 1142')
    check('DB 报表可读取汇总',sql('SELECT COUNT(*) FROM v_activity_stat',cnf)[0]==0,'SELECT v_activity_stat')
    with tempfile.TemporaryDirectory() as td:
        opt=Path(td)/'app.cnf';opt.write_text('[client]\nuser='+c['DB_USER']+'\npassword='+c['DB_PASSWORD']+'\nhost=127.0.0.1\nport='+c['DB_PORT']+'\n')
        rc,_,err=sql('CREATE TABLE qa_denied_'+seq+'(id int)',opt,False)
        check('DB 应用拒绝 DDL',rc and '1142' in err,'MySQL 1142')
        rc,_,err=sql('CALL sp_refresh_activity_status(NOW(),@n)',opt,False)
        check('DB 应用拒绝 EXECUTE',rc and '1370' in err,'MySQL 1370')
    adm.call('DELETE',f'/api/admin/activities/{i}')
    h=sql(f"SELECT CHAR_LENGTH(password_hash),LEFT(password_hash,4) FROM sys_admin WHERE admin_id={admin}")[1]
    check('DB BCrypt',h.startswith('60\t$2'),h)
    n=sql('SELECT COUNT(*) FROM v_activity_count_check')[1];check('DB 全库计数一致',n=='0','差异行 '+n)
    (ROOT/'tests/db-results.json').write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding='utf8')
    print('Database checks passed',len(results))
if __name__=='__main__':main()
