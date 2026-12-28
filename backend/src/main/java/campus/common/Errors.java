package campus.common;

import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.multipart.MaxUploadSizeExceededException;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;
import org.springframework.dao.DataAccessException;
import org.springframework.web.servlet.resource.NoResourceFoundException;

@RestControllerAdvice
public class Errors {
    private ResponseEntity<Result<Void>> error(int code,String text) {
        return ResponseEntity.status(code).body(new Result<>(code,text,null));
    }
    @ExceptionHandler(Problem.class) ResponseEntity<?> business(Problem e){return error(e.status,e.getMessage());}
    @ExceptionHandler(MethodArgumentNotValidException.class) ResponseEntity<?> validation(MethodArgumentNotValidException e){
        var field=e.getBindingResult().getFieldErrors().get(0);
        return error(400,field.getField()+" "+field.getDefaultMessage());
    }
    @ExceptionHandler({HttpMessageNotReadableException.class,MethodArgumentTypeMismatchException.class,org.springframework.web.bind.ServletRequestBindingException.class,org.springframework.web.multipart.support.MissingServletRequestPartException.class})
    ResponseEntity<?> malformed(){return error(400,"请求参数缺失或格式错误");}
    @ExceptionHandler(MaxUploadSizeExceededException.class) ResponseEntity<?> size(){return error(413,"单个附件上限为 10 MB");}
    @ExceptionHandler(NoResourceFoundException.class) ResponseEntity<?> missing(){return error(404,"资源不存在");}
    @ExceptionHandler(DataAccessException.class) ResponseEntity<?> database(DataAccessException e){
        org.slf4j.LoggerFactory.getLogger(Errors.class).warn("数据库操作失败，异常类别 {}",e.getClass().getSimpleName());
        return error(503,"数据库操作失败，请检查连接或稍后重试");
    }
}
