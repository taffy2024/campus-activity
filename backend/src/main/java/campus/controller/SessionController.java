package campus.controller;

import campus.common.Result;
import java.security.Principal;
import java.util.Map;
import org.springframework.web.bind.annotation.*;
import org.springframework.security.web.csrf.CsrfToken;

@RestController
public class SessionController {
    @GetMapping("/api/csrf") Result<?> csrf(CsrfToken token){return Result.ok(Map.of("token",token.getToken(),"header",token.getHeaderName()));}
    @GetMapping("/api/admin/auth/me") Result<?> identity(Principal principal){return Result.ok(Map.of("username",principal.getName()));}
}
