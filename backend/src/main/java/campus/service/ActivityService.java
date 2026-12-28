package campus.service;

import campus.common.Problem;
import campus.dto.ActivityForm;
import campus.entity.Activity;
import campus.mapper.*;
import java.net.URI;
import java.time.*;
import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.transaction.annotation.*;
import org.springframework.dao.DuplicateKeyException;
import static campus.common.Problem.require;

@Service
public class ActivityService {
    private final ActivityMapper db;
    private final AdminMapper admins;
    private final Clock clock;
    public ActivityService(ActivityMapper db,AdminMapper admins,Clock clock){this.db=db;this.admins=admins;this.clock=clock;}
    public List<Activity> list(Integer type,Integer status,LocalDateTime from,LocalDateTime to,String keyword){
        require(from==null || to==null || !from.isAfter(to),"起始日期不能晚于结束日期");
        return db.list(type,status,from,to,keyword);
    }
    public Activity detail(long id){return found(db.detail(id));}
    public Activity publicActivity(String no){return found(db.byNo(no));}
    private Activity found(Activity a){if(a==null)throw new Problem(404,"活动不存在或已删除");return a;}
    public Activity locked(long id){
        if(db.lockId(id)==null)throw new Problem(404,"活动不存在或已删除");
        return detail(id);
    }
    public Activity locked(String no){
        Long id=db.lockNo(no);
        if(id==null)throw new Problem(404,"活动不存在或已删除");
        return detail(id);
    }
    public long admin(String name){return admins.find(name).id();}
    public void audit(long admin,String action,long id){db.log(admin,action,id);}
    public void validPage(Activity a){
        require(a.publishedAt()!=null,"活动尚未发布");
        require(a.renderStatus()!=null && a.renderStatus()==1,"宣传页暂不可用，请联系管理员重新生成");
        var now=LocalDateTime.now(clock);
        require(a.validFrom()!=null && !now.isBefore(a.validFrom()) && a.validTo()!=null && now.isBefore(a.validTo()) && now.isBefore(a.signupDeadline()),"宣传页已失效，报名已截止");
    }
    private void validate(ActivityForm f){
        require(f.startTime().withNano(0).isBefore(f.endTime().withNano(0)) && !f.signupDeadline().isAfter(f.startTime()),"请检查报名截止、开始和结束时间");
        require(db.typeValid(f.typeId())==1,"活动类型无效");
        if(f.liveUrl()!=null && !f.liveUrl().isBlank()){
            try{URI u=URI.create(f.liveUrl());require(u.getHost()!=null && u.getUserInfo()==null && Set.of("https","http").contains(u.getScheme()),"直播地址需要有效的 HTTP(S) 链接");}
            catch(IllegalArgumentException e){throw new Problem(400,"直播链接格式错误");}
        }
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Activity create(ActivityForm f,String username){
        validate(f);long admin=admin(username);
        for(int i=0;i<6;i++){
            String no=UUID.randomUUID().toString().substring(0,8).toUpperCase(Locale.ROOT);
            try{db.insert(no,f,admin);}
            catch(DuplicateKeyException collision){continue;}
            Activity a=publicActivity(no);
            db.log(admin,"CREATE_ACTIVITY",a.id());
            return a;
        }
        throw new Problem(409,"编号分配冲突，请重试");
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Activity edit(long id,ActivityForm f,String username){
        var old=locked(id); validate(f);
        require(f.capacity()>=old.registeredCount(),"人数上限不能低于有效报名人数");
        if(db.edit(id,f)!=1)throw new Problem(409,"活动已被修改，请重新加载后编辑");
        db.refreshOne(id);
        if(old.publishedAt()!=null)db.stale(id);
        db.log(admin(username),"EDIT_ACTIVITY",id);
        return detail(id);
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public Activity publish(long id,String username,boolean regenerate){
        var a=locked(id);
        if(regenerate)require(a.publishedAt()!=null,"草稿请先发布");
        else {
            require(a.publishedAt()==null,"已发布，请使用重新生成");
            require(LocalDateTime.now(clock).isBefore(a.signupDeadline()),"报名已截止，无法首次发布");
            require(!a.title().isBlank() && !a.location().isBlank() && a.capacity()>0 && db.typeValid(a.typeId())==1,"活动基本资料不完整或类型已停用");
            db.publish(id);
        }
        db.render(id);
        db.refreshOne(id);
        db.log(admin(username),regenerate?"REGENERATE_PAGE":"PUBLISH_ACTIVITY",id);
        return detail(id);
    }
    @Transactional public void remove(long id,String username){
        locked(id);db.remove(id);db.log(admin(username),"DELETE_ACTIVITY",id);
    }
    @Scheduled(fixedDelay=15000) @Transactional public void refresh(){db.refresh();}
    public List<Map<String,Object>> types(){return db.types();}
    public List<Map<String,Object>> colleges(){return db.colleges();}
}
