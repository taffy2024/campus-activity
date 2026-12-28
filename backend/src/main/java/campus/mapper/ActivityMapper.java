package campus.mapper;

import campus.entity.Activity;
import campus.dto.ActivityForm;
import java.time.LocalDateTime;
import java.util.*;
import org.apache.ibatis.annotations.*;
public interface ActivityMapper {
    List<Activity> list(Integer type,Integer status,LocalDateTime from,LocalDateTime to,String keyword);
    Activity detail(long id);
    Activity byNo(String no);
    @Select("SELECT activity_id FROM activity WHERE activity_id=#{id} AND deleted_at IS NULL FOR UPDATE") Long lockId(long id);
    @Select("SELECT activity_id FROM activity WHERE activity_no=#{no} AND deleted_at IS NULL FOR UPDATE") Long lockNo(String no);
    void insert(String no,ActivityForm f,long admin);
    int edit(long id,ActivityForm f);
    @Update("UPDATE activity SET deleted_at=NOW(),version=version+1 WHERE activity_id=#{id}") void remove(long id);
    @Update("UPDATE activity SET published_at=NOW(),version=version+1 WHERE activity_id=#{id} AND published_at IS NULL") void publish(long id);
    void render(long id);
    @Update("UPDATE activity_page SET render_status=2 WHERE activity_id=#{id}") void stale(long id);
    int refresh();
    void refreshOne(long id);
    @Select("SELECT COUNT(*) FROM activity_type WHERE type_id=#{id} AND is_enabled=1") int typeValid(int id);
    @Select("SELECT type_id id,type_name name FROM activity_type WHERE is_enabled=1 ORDER BY sort_no") List<Map<String,Object>> types();
    @Select("SELECT college_id id,college_name name FROM college WHERE is_enabled=1 ORDER BY sort_no") List<Map<String,Object>> colleges();
    @Insert("INSERT INTO operation_log(admin_id,action_code,target_type,target_id) VALUES(#{admin},#{action},'activity',#{id})") void log(long admin,String action,long id);
}
