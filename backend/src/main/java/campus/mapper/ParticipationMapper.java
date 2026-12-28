package campus.mapper;

import org.apache.ibatis.annotations.*;
import java.util.*;
public interface ParticipationMapper {
    @Select("SELECT college_id FROM college WHERE college_id=#{id} AND is_enabled=1 FOR SHARE") Integer college(int id);
    @Select("SELECT checkin_status FROM registration WHERE activity_id=#{id} AND phone=#{phone} AND active_flag=1 FOR UPDATE")
    Integer signed(long id,String phone);
    @Insert("INSERT INTO registration(activity_id,participant_name,phone,college_id) VALUES(#{id},#{name},#{phone},#{college})")
    void insert(long id,String name,String phone,int college);
    @Update("UPDATE activity SET registered_count=registered_count+1 WHERE activity_id=#{id}") void increment(long id);
    @Update("UPDATE registration SET checkin_status=1,checkin_at=NOW() WHERE activity_id=#{id} AND phone=#{phone} AND active_flag=1 AND checkin_status=0")
    int checkin(long id,String phone);
    @Select("SELECT participant_name name,phone,college_name college,registered_at registeredAt,checkin_status checked,checkin_at checkinAt FROM v_registration_detail WHERE activity_id=#{id} ORDER BY registration_id DESC")
    List<Map<String,Object>> roster(long id);
}
