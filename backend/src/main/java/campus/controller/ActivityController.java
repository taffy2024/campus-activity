package campus.controller;

import campus.common.Result;
import campus.dto.ActivityForm;
import campus.service.*;
import campus.util.PublicLinks;
import jakarta.validation.Valid;
import java.security.Principal;
import java.time.LocalDateTime;
import java.util.Map;
import org.springframework.web.bind.annotation.*;

@RestController
@RequestMapping("/api/admin/activities")
public class ActivityController {
    private final ActivityService service;
    private final ParticipationService participants;
    private final AttachmentService files;
    private final PublicLinks links;
    public ActivityController(ActivityService service,ParticipationService participants,AttachmentService files,PublicLinks links){
        this.service=service;this.participants=participants;this.files=files;this.links=links;
    }
    @GetMapping Result<?> list(@RequestParam(required=false) Integer type,@RequestParam(required=false) Integer status,
      @RequestParam(required=false) LocalDateTime from,@RequestParam(required=false) LocalDateTime to,@RequestParam(required=false) String keyword){
        return Result.ok(service.list(type,status,from,to,keyword));
    }
    @GetMapping("/{id}") Result<?> detail(@PathVariable long id){
        var a=service.detail(id);
        return Result.ok(Map.of("activity",a,"attachments",files.list(id),"pageUrl",links.base+"/act/"+a.activityNo(),"signupUrl",links.base+"/signup/"+a.activityNo()));
    }
    @PostMapping Result<?> create(@RequestBody @Valid ActivityForm f,Principal p){return Result.ok(service.create(f,p.getName()));}
    @PutMapping("/{id}") Result<?> edit(@PathVariable long id,@RequestBody @Valid ActivityForm f,Principal p){return Result.ok(service.edit(id,f,p.getName()));}
    @DeleteMapping("/{id}") Result<?> remove(@PathVariable long id,Principal p){service.remove(id,p.getName());return Result.ok(null);}
    @PostMapping("/{id}/publish") Result<?> publish(@PathVariable long id,Principal p){return Result.ok(service.publish(id,p.getName(),false));}
    @PostMapping("/{id}/regenerate") Result<?> regenerate(@PathVariable long id,Principal p){return Result.ok(service.publish(id,p.getName(),true));}
    @GetMapping("/{id}/registrations") Result<?> roster(@PathVariable long id){return Result.ok(participants.roster(id));}
    @GetMapping("/{id}/statistics") Result<?> statistics(@PathVariable long id){
        var a=service.detail(id);
        return Result.ok(Map.of("registered",a.registeredCount(),"checked",a.checkedIn(),"remaining",a.remaining(),
            "rate",a.registeredCount()==0?0:Math.round(1000.0*a.checkedIn()/a.registeredCount())/10.0));
    }
    @GetMapping("/{id}/checkin/qrcode") Result<?> ticket(@PathVariable long id){return Result.ok(participants.ticket(id));}
}
