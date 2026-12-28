package campus.controller;

import campus.common.Result;
import campus.service.AttachmentService;
import java.io.IOException;
import java.security.Principal;
import java.nio.charset.StandardCharsets;
import org.springframework.core.io.FileSystemResource;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

@RestController
public class AttachmentController {
    private final AttachmentService files;
    public AttachmentController(AttachmentService files){this.files=files;}
    @PostMapping("/api/admin/activities/{id}/attachments") Result<?> upload(@PathVariable long id,@RequestParam MultipartFile file,Principal p)throws IOException{
        files.add(id,p.getName(),file);return Result.ok(null);
    }
    @DeleteMapping("/api/admin/attachments/{id}") Result<?> remove(@PathVariable long id,Principal p){files.remove(id,p.getName());return Result.ok(null);}
    @GetMapping("/api/admin/attachments/{id}") ResponseEntity<?> admin(@PathVariable long id,@RequestParam(defaultValue="false") boolean preview)throws IOException{return download(id,false,preview);}
    @GetMapping("/api/public/attachments/{id}") ResponseEntity<?> publicFile(@PathVariable long id,@RequestParam(defaultValue="false") boolean preview)throws IOException{return download(id,true,preview);}
    private ResponseEntity<?> download(long id,boolean publicAccess,boolean preview)throws IOException{
        var f=files.get(id,publicAccess);
        var disposition=preview?ContentDisposition.inline():ContentDisposition.attachment();
        return ResponseEntity.ok().contentType(MediaType.parseMediaType(f.mime())).header("X-Content-Type-Options","nosniff")
          .header("Content-Security-Policy","sandbox; default-src 'none'").header("Content-Disposition",disposition.filename(f.name(),StandardCharsets.UTF_8).build().toString())
          .body(new FileSystemResource(files.path(f)));
    }
}
