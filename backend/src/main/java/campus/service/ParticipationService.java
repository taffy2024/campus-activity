package campus.service;

import campus.common.Problem;
import campus.dto.Participation.*;
import campus.entity.Activity;
import campus.mapper.ParticipationMapper;
import campus.util.*;
import java.time.*;
import java.util.*;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.*;
import static campus.common.Problem.require;

@Service
public class ParticipationService {
    private final ActivityService activities;
    private final ParticipationMapper db;
    private final CheckinToken tokens;
    private final PublicLinks links;
    private final Clock clock;
    public ParticipationService(ActivityService activities,ParticipationMapper db,CheckinToken tokens,PublicLinks links,Clock clock){
        this.activities=activities;this.db=db;this.tokens=tokens;this.links=links;this.clock=clock;
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public void register(String no,Signup f){
        // 抢同一名额的请求依次取得活动行锁，校验、插入及计数在同一事务提交。
        var a=activities.locked(no);
        require(a.publishedAt()!=null,"活动尚未发布");
        require(a.status()!=3,"活动已结束");require(a.status()==1,"报名已截止");
        activities.validPage(a);
        require(db.college(f.collegeId())!=null,"学院不存在或已停用");
        require(db.signed(a.id(),f.phone())==null,"该手机号已报名，请勿重复报名");
        require(a.remaining()>0,"名额已满");
        // 数据库联合唯一键为有效报名提供第二层保护。
        db.insert(a.id(),f.name().strip(),f.phone(),f.collegeId());
        db.increment(a.id());
    }
    private Activity checkWindow(Activity a){
        var now=LocalDateTime.now(clock);
        require(a.publishedAt()!=null,"未发布活动不能签到");
        require(!now.isBefore(a.startTime().minusMinutes(30)) && now.isBefore(a.endTime()),"当前不在签到时段内");
        return a;
    }
    public Map<String,Object> ticket(long id){
        var a=checkWindow(activities.detail(id));
        var t=tokens.issue(a.activityNo());
        var url=links.base+"/checkin/"+a.activityNo()+"?token="+t.token();
        return Map.of("image","data:image/png;base64,"+Base64.getEncoder().encodeToString(links.png(url)),
          "serverTime",t.serverTime(),"expiresAt",t.expiresAt(),"url",url);
    }
    public Map<String,Object> context(String no,String token){
        var a=checkWindow(activities.publicActivity(no));tokens.verify(a.activityNo(),token);
        long window=Long.parseLong(token.substring(0,token.indexOf('.')));
        return Map.of("title",a.title(),"expiresAt",(window+1)*30000,"serverTime",clock.millis());
    }
    @Transactional(isolation=Isolation.READ_COMMITTED)
    public void checkin(String no,Checkin f){
        var a=checkWindow(activities.locked(no));
        tokens.verify(a.activityNo(),f.token());
        Integer checked=db.signed(a.id(),f.phone());
        require(checked!=null,"此手机号没有报名该活动");
        // 条件更新只允许从未签到转到已签到，保留首次签到时间。
        require(checked==0 && db.checkin(a.id(),f.phone())==1,"已完成签到，请勿重复提交");
    }
    public List<Map<String,Object>> roster(long id){activities.detail(id);return db.roster(id);}
}
