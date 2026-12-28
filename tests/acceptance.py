"""HTTP 黑盒验收。仅对专用演示库执行；会新建活动并在结束后逻辑删除。Python 3 标准库。"""

def fixturePhone(group, digit=''):
    return f'199{group:07d}{digit}'

import concurrent.futures, http.cookiejar, urllib.request, urllib.parse, urllib.error
import json, sys, time, os, threading, base64
from pathlib import Path
from datetime import datetime,timedelta,timezone
ROOT=Path(__file__).resolve().parents[1]
BEIJING=timezone(timedelta(hours=8))
def now(): return datetime.now(BEIJING).replace(tzinfo=None,microsecond=0)
def iso(value): return value.isoformat()
BASE=os.environ.get('TEST_URL','http://127.0.0.1:8080')
class Client:
    def __init__(self):
        self.opener=urllib.request.build_opener(urllib.request.ProxyHandler({}),urllib.request.HTTPCookieProcessor(http.cookiejar.CookieJar()))
    def call(self,method,path,body=None,encoding=None,csrf=True):
        headers={}
        if method!='GET' and csrf:
            status,c=self.call('GET','/api/csrf')
            assert status==200,c
            headers[c['data']['header']]=c['data']['token']
        if body is not None:
            if encoding=='form':
                data=urllib.parse.urlencode(body).encode();headers['Content-Type']='application/x-www-form-urlencoded'
            elif isinstance(body,bytes):
                data=body;headers['Content-Type']=encoding
            else:
                data=json.dumps(body).encode();headers['Content-Type']='application/json'
        else:data=None
        req=urllib.request.Request(BASE+path,data=data,headers=headers,method=method)
        try:r=self.opener.open(req,timeout=15)
        except urllib.error.HTTPError as e:r=e
        with r:
            data=r.read()
            if 'application/json' in r.headers.get('Content-Type',''):data=json.loads(data)
            return r.status,data
def config():
    return dict(l.split('=',1) for l in (ROOT/'config/local.env').read_text('utf-8-sig').splitlines() if '=' in l)
def main():
    out=[];adm=Client();anon=Client();made=[]
    def record(case,detail):
        out.append(dict(case=case,result='PASS',observed=str(detail),time=datetime.now(BEIJING).isoformat(timespec='seconds')))
        print(case,detail,flush=True)
    def expect(case,response,code=200,contains=None):
        s,d=response
        if s!=code or (contains and contains not in str(d)):raise AssertionError((case,s,str(d)[:450],code,contains))
        record(case,'HTTP '+str(s)+' '+(d.get('message','') if isinstance(d,dict) else ''))
        return d.get('data') if isinstance(d,dict) else d
    ad='/api/admin/activities';pub='/api/public/activities/';c=config()
    def make(title,cap=15):
        f=dict(title='验收·'+title,typeId=1,summary='验收专用活动',content='通过真实 API 写入',location='报告厅',startTime=iso(now()+timedelta(hours=3)),endTime=iso(now()+timedelta(hours=6)),signupDeadline=iso(now()+timedelta(hours=1)),capacity=cap,liveUrl='https://example.org/')
        f['title']+=' '+str(time.time_ns())
        a=expect('CRUD 创建 '+title,adm.call('POST',ad,f));made.append(a['id']);return f,a
    def register(no,phone,name='验收参与人',college=1,client=None):
        return (client or anon).call('POST',pub+no+'/register',dict(phone=phone,name=name,collegeId=college))
    def sign(no,phone,token,client=None):return (client or anon).call('POST',pub+no+'/checkin',dict(phone=phone,token=token))
    def edit(f,a,**changes):
        form={**f,**changes,'version':a['version']}
        return form,expect('CRUD 更新',adm.call('PUT',ad+'/'+str(a['id']),form))
    def publish(a):
        return expect('PAGE 首次发布',adm.call('POST',ad+'/'+str(a['id'])+'/publish'))
    def ticket(path):
        d=expect('SIGN 管理员二维码',adm.call('GET',path+'/checkin/qrcode'))
        if d['expiresAt']-d['serverTime']<6500:
            time.sleep((d['expiresAt']-d['serverTime'])/1000+.1)
            d=expect('SIGN 取得完整窗口',adm.call('GET',path+'/checkin/qrcode'))
        return d,urllib.parse.parse_qs(urllib.parse.urlsplit(d['url']).query)['token'][0]
    try:
        expect('AUTH 未授权',anon.call('GET',ad),401)
        expect('AUTH 缺少 CSRF',adm.call('POST','/api/admin/auth/login',{},'form',False),403)
        expect('AUTH 错误密码',adm.call('POST','/api/admin/auth/login',dict(username=c['DEMO_ADMIN_NAME'],password='invalid'),'form'),401)
        expect('AUTH 正常登录',adm.call('POST','/api/admin/auth/login',dict(username=c['DEMO_ADMIN_NAME'],password=c['DEMO_ADMIN_PASSWORD']),'form'))
        expect('AUTH 会话',adm.call('GET','/api/admin/auth/me'),contains=c['DEMO_ADMIN_NAME'])
        f,a=make('流程');id=a['id'];no=a['activityNo'];path=ad+'/'+str(id);phone=fixturePhone(1,1)
        expect('REG 草稿拒绝',register(no,phone),400,'尚未发布')
        for key,val in [('title',''),('capacity',0),('typeId',254),('liveUrl','invalid'),('startTime',f['endTime']),('signupDeadline',f['endTime'])]:
            expect('CRUD 表单校验 '+key,adm.call('POST',ad,{**f,key:val}),400)
        a=publish(a);first=a['publishedAt']
        info=expect('PAGE 公开宣传',anon.call('GET',pub+no),contains=f['liveUrl'])
        assert 'phone' not in info and 'hash' not in info
        qr=expect('PAGE 报名二维码 PNG',anon.call('GET',pub+no+'/qr'));assert qr.startswith(b'\x89PNG')
        time_range=urllib.parse.urlencode(dict(type=1,status=1,keyword=f['title'],**{'from':iso(now()),'to':iso(now()+timedelta(days=1))}))
        rows=expect('LIST 四条件组合',adm.call('GET',ad+'?'+time_range));assert [x['id'] for x in rows]==[id]
        expect('REG 手机格式',register(no,'bad'),400);expect('REG 空姓名',register(no,phone,' '),400);expect('REG 不存在学院',register(no,phone,college=65534),400)
        if os.environ.get('TEST_DISABLED_COLLEGE'):expect('REG 停用学院',register(no,phone,college=int(os.environ['TEST_DISABLED_COLLEGE'])),400,'停用')
        for p in range(1,5):expect('REG 正常报名 '+str(p),register(no,fixturePhone(1)+str(p)))
        expect('REG 重复报名',register(no,phone),400,'重复')
        expect('CRUD 降低容量',adm.call('PUT',path,{**f,'version':a['version'],'capacity':1}),400)
        boundary='campusBoundary'
        payload=('--'+boundary+'\r\nContent-Disposition: form-data; name="file"; filename="notes.txt"\r\nContent-Type: text/plain\r\n\r\ncampus-test\r\n--'+boundary+'--\r\n').encode()
        expect('FILE 上传',adm.call('POST',path+'/attachments',payload,'multipart/form-data; boundary='+boundary))
        details=expect('CRUD 详情',adm.call('GET',path));fid=details['attachments'][0]['id']
        assert expect('FILE 公开下载',anon.call('GET','/api/public/attachments/'+str(fid)))==b'campus-test'
        expect('FILE 删除',adm.call('DELETE','/api/admin/attachments/'+str(fid)));expect('FILE 删除后失效',anon.call('GET','/api/public/attachments/'+str(fid)),404)
        future=dict(startTime=iso(now()+timedelta(minutes=5)),endTime=iso(now()+timedelta(hours=1)),signupDeadline=iso(now()-timedelta(minutes=1)))
        f,a=edit(f,a,**future)
        expect('CRUD 乐观锁冲突',adm.call('PUT',path,{**f,'version':0}),409)
        a=expect('PAGE 截止后重新生成',adm.call('POST',path+'/regenerate'));assert a['publishedAt']==first and a['activityNo']==no
        roster=expect('REG 编辑后名单保留',adm.call('GET',path+'/registrations'));assert len(roster)==4
        expect('PAGE 过期',anon.call('GET',pub+no),400);expect('REG 截止',register(no,fixturePhone(1,8)),400,'截止')
        d,t=ticket(path);assert d['url'].startswith(c['PUBLIC_BASE_URL']+'/checkin/')
        expect('SIGN 签到上下文',anon.call('GET',pub+no+'/checkin?token='+t))
        expect('SIGN 缺少令牌',anon.call('POST',pub+no+'/checkin',dict(phone=phone)),400)
        expect('SIGN 篡改令牌',sign(no,phone,t+'a'),400)
        expect('SIGN 未报名',sign(no,fixturePhone(1,9),t),400)
        expect('SIGN 报名截止后签到',sign(no,phone,t))
        expect('SIGN 同码第二人',sign(no,fixturePhone(1,2),t))
        expect('SIGN 重复签到',sign(no,phone,t),400,'重复')
        with concurrent.futures.ThreadPoolExecutor(6) as ex:results=list(ex.map(lambda _:sign(no,fixturePhone(1,3),t,Client())[0],range(6)))
        assert sorted(results)==[200]+[400]*5,results;record('SIGN 同号并发',results)
        f2,b=make('抢座',1);b=publish(b);p2=ad+'/'+str(b['id']);n2=b['activityNo']
        with concurrent.futures.ThreadPoolExecutor(8) as ex:results=list(ex.map(lambda i:register(n2,fixturePhone(2)+str(i),client=Client())[0],range(8)))
        assert sorted(results)==[200]+[400]*7,results;record('REG 八人抢最后一席',results)
        stat=expect('REG 并发后的统计',adm.call('GET',p2+'/statistics'));assert stat['registered']==1 and stat['remaining']==0
        expect('REG 满额',register(n2,fixturePhone(1,9)),400,'名额已满')
        expect('SIGN 时段外',sign(n2,phone,t),400,'时段')
        f2,b=edit(f2,b,**future)
        d,t=ticket(path);expect('SIGN 其他活动令牌',sign(n2,phone,t),400,'二维码')
        delay=max(0,(d['expiresAt']-d['serverTime'])/1000)+.2
        time.sleep(delay);new,t2=ticket(path);assert t!=t2 and d['image']!=new['image'];record('SIGN 跨实际窗口换码',f"wait {delay:.2f}s")
        expect('SIGN 旧码失效',sign(no,fixturePhone(1,4),t),400,'过期')
        f,a=edit(f,a,startTime=iso(now()-timedelta(hours=2)),endTime=iso(now()-timedelta(minutes=1)),signupDeadline=iso(now()-timedelta(hours=3)))
        expect('REG 已结束',register(no,fixturePhone(1,9)),400,'已结束')
        expect('PAGE 结束后重新生成',adm.call('POST',path+'/regenerate'))
        expect('CRUD 结束后删除',adm.call('DELETE',path))
        expect('REG 已删除',register(no,phone),404);expect('SIGN 已删除',sign(no,phone,t2),404);expect('PAGE 已删除',anon.call('GET',pub+no),404)
        ft,x=make('状态随时间');xp=ad+'/'+str(x['id'])
        ft,x=edit(ft,x,signupDeadline=iso(now()+timedelta(seconds=5)));x=publish(x);assert x['status']==1;time.sleep(5.3)
        x=expect('LIST 跨真实截止点',adm.call('GET',xp))['activity'];assert x['status']==2
        for pathurl in ['/admin/activities','/act/'+n2,'/signup/'+n2,'/checkin/'+n2]:
            html=expect('DEPLOY 路由刷新 '+pathurl.split('/')[1],anon.call('GET',pathurl));assert b'id="app"' in html
        expect('DEPLOY 未知 API',anon.call('GET','/api/unknown'),404)
        for obj in made:
            if obj!=id:expect('CRUD 清理验收活动',adm.call('DELETE',ad+'/'+str(obj)))
        expect('AUTH 退出',adm.call('POST','/api/admin/auth/logout'));expect('AUTH 退出后拒绝',adm.call('GET',ad),401)
    except Exception as e:
        out.append(dict(case='中断',result='FAIL',observed=str(e)[:600]));raise
    finally:
        dest=Path(os.environ.get('TEST_RESULTS',ROOT/'tests/http-results.json'))
        dest.write_text(json.dumps(out,ensure_ascii=False,indent=2),encoding='utf8')
if __name__=='__main__':main()
