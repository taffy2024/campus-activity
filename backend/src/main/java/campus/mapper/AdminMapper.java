package campus.mapper;

import org.apache.ibatis.annotations.*;
public interface AdminMapper {
    record Admin(long id,String username,String hash,String name,int enabled){}
    @Select("SELECT admin_id id,username,password_hash hash,real_name name,status enabled FROM sys_admin WHERE username=#{name} AND deleted_at IS NULL")
    Admin find(String name);
    @Select("SELECT COUNT(*) FROM sys_admin WHERE username=#{name}") int exists(String name);
    @Insert("INSERT INTO sys_admin(username,password_hash,real_name,role_id) VALUES(#{name},#{hash},'演示管理员',1)")
    void create(String name,String hash);
    @Update("UPDATE sys_admin SET last_login_at=NOW() WHERE username=#{name}") void loginTime(String name);
}
