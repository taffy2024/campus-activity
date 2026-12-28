package campus.controller;

import campus.common.Result;
import campus.dto.Participation.*;
import campus.service.*;
import campus.util.PublicLinks;
import jakarta.validation.Valid;
import java.util.*;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/public")
public class PublicController {
    private final ActivityService activities;
    private final ParticipationService participants;
    private final AttachmentService files;
    private final PublicLinks links;
    public PublicController(ActivityService activities,ParticipationService participants,AttachmentService files,PublicLinks links){
        this.activities=activities;this.participants=participants;this.files=files;this.links=links;
    }
    @GetMapping("/colleges") Result<?> colleges(){return Result.ok(activities.colleges());}
    @GetMapping("/types") Result<?> types(){return Result.ok(activities.types());}
    @GetMapping("/activities/{no}") Result<?> info(@PathVariable String no){
        var a=activities.publicActivity(no);activities.validPage(a);
        var info=new LinkedHashMap<String,Object>();
        info.put("activityNo",a.activityNo());info.put("title",a.title());info.put("typeName",a.typeName());info.put("summary",a.summary());
        info.put("content",a.content());info.put("location",a.location());info.put("startTime",a.startTime());info.put("endTime",a.endTime());
        info.put("signupDeadline",a.signupDeadline());info.put("registeredCount",a.registeredCount());info.put("capacity",a.capacity());
        info.put("liveUrl",a.liveUrl());info.put("attachments",files.list(a.id()));
        return Result.ok(info);
    }
    @GetMapping(value="/activities/{no}/qr",produces="image/png") byte[] qr(@PathVariable String no){
        var a=activities.publicActivity(no);activities.validPage(a);return links.png(links.base+"/signup/"+a.activityNo());
    }
    @PostMapping("/activities/{no}/register") Result<?> register(@PathVariable String no,@Valid @RequestBody Signup f){participants.register(no,f);return Result.ok(null);}
    @GetMapping("/activities/{no}/checkin") Result<?> context(@PathVariable String no,@RequestParam String token){return Result.ok(participants.context(no,token));}
    @PostMapping("/activities/{no}/checkin") Result<?> checkin(@PathVariable String no,@Valid @RequestBody Checkin f){participants.checkin(no,f);return Result.ok(null);}
}
