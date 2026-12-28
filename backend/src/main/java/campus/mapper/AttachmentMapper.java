package campus.mapper;

import org.apache.ibatis.annotations.*;
import java.util.*;
public interface AttachmentMapper {
    record FileRow(long id,long activityId,String name,String stored,long size,String mime){}
    String COLUMNS="attachment_id id,activity_id activityId,file_name name,file_url AS `stored`,file_size size,mime_type mime";
    @Select("SELECT "+COLUMNS+" FROM activity_attachment WHERE attachment_id=#{id} AND deleted_at IS NULL") FileRow get(long id);
    @Select("SELECT attachment_id id,file_name name,file_size size,mime_type mime FROM activity_attachment WHERE activity_id=#{id} AND deleted_at IS NULL ORDER BY attachment_id")
    List<Map<String,Object>> list(long id);
    @Insert("INSERT INTO activity_attachment(activity_id,file_name,file_url,file_size,mime_type,uploaded_by) VALUES(#{id},#{name},#{stored},#{size},#{mime},#{admin})")
    void insert(long id,String name,String stored,long size,String mime,long admin);
    @Update("UPDATE activity_attachment SET deleted_at=NOW() WHERE attachment_id=#{id} AND deleted_at IS NULL") int remove(long id);
}
