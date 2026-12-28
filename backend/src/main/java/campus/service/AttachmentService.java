package campus.service;

import campus.common.Problem;
import campus.mapper.*;
import java.nio.file.*;
import java.io.*;
import java.util.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.*;
import org.springframework.web.multipart.MultipartFile;
import static campus.common.Problem.require;

@Service
public class AttachmentService {
    private final Path root;
    private final ActivityService activities;
    private final AttachmentMapper db;
    private static final Map<String,String> TYPES=Map.of("pdf","application/pdf","png","image/png","jpg","image/jpeg","jpeg","image/jpeg","txt","text/plain");
    public AttachmentService(@Value("${UPLOAD_DIR:runtime/uploads}") String dir,ActivityService activities,AttachmentMapper db)throws IOException {
        this.activities=activities;this.db=db;
        root=Files.createDirectories(Path.of(dir).toAbsolutePath().normalize()).toRealPath();
    }
    public List<Map<String,Object>> list(long id){return db.list(id);}
    @Transactional(rollbackFor=Exception.class)
    public void add(long id,String username,MultipartFile file)throws IOException{
        activities.locked(id);
        String name=file.getOriginalFilename();
        require(name!=null && !name.isBlank() && name.length()<=200 && !name.contains("/") && !name.contains("\\") && name.chars().noneMatch(Character::isISOControl),"附件名称无效");
        String ext=name.substring(name.lastIndexOf('.')+1).toLowerCase(Locale.ROOT);
        require(TYPES.containsKey(ext) && !file.isEmpty() && file.getSize()<=10*1024*1024,"支持 10 MB 以内的 PDF、PNG、JPEG、TXT 文件");
        String stored=UUID.randomUUID()+"."+ext; Path path=root.resolve(stored);
        TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization(){
            public void afterCompletion(int status){if(status==STATUS_ROLLED_BACK)try{Files.deleteIfExists(path);}catch(IOException e){org.slf4j.LoggerFactory.getLogger(AttachmentService.class).warn("附件回滚清理失败 {}",stored);}}
        });
        try(var in=file.getInputStream()){Files.copy(in,path);}
        long admin=activities.admin(username);
        db.insert(id,name,stored,file.getSize(),TYPES.get(ext),admin);
        // 审计与附件元数据共用数据库事务。
        log(admin,"UPLOAD_ATTACHMENT",id);
    }
    private final void log(long admin,String action,long id){activities.audit(admin,action,id);}
    public AttachmentMapper.FileRow get(long id,boolean publicAccess){
        var f=db.get(id);if(f==null)throw new Problem(404,"附件不存在");
        var a=activities.detail(f.activityId());if(publicAccess)activities.validPage(a);
        return f;
    }
    public Path path(AttachmentMapper.FileRow f)throws IOException {
        Path path=root.resolve(f.stored()).normalize();
        if(!path.startsWith(root) || !Files.isRegularFile(path) || !path.toRealPath().startsWith(root))throw new Problem(404,"附件文件不存在");
        return path;
    }
    @Transactional public void remove(long id,String username){
        var f=get(id,false); activities.locked(f.activityId());db.remove(id);log(activities.admin(username),"DELETE_ATTACHMENT",f.activityId());
    }
}
