package campus.entity;

import java.time.LocalDateTime;
public record Activity(long id,String activityNo,String title,int typeId,String typeName,String summary,String content,
    String location,LocalDateTime startTime,LocalDateTime endTime,LocalDateTime signupDeadline,int capacity,
    int registeredCount,int status,String liveUrl,int version,LocalDateTime publishedAt,int checkedIn,
    Integer renderVersion,Integer renderStatus,LocalDateTime validFrom,LocalDateTime validTo) {
    public int remaining(){ return capacity-registeredCount; }
}
