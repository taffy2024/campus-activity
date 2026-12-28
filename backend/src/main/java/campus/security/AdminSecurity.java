package campus.security;

import campus.mapper.AdminMapper;
import com.fasterxml.jackson.databind.ObjectMapper;
import campus.common.Result;
import org.springframework.context.annotation.*;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.core.userdetails.*;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.authorization.AuthorizationDecision;
import jakarta.servlet.http.HttpServletResponse;
import java.io.IOException;

@Configuration
public class AdminSecurity {
    @Bean BCryptPasswordEncoder encoder(){ return new BCryptPasswordEncoder(); }
    @Bean UserDetailsService users(AdminMapper mapper){
        return name -> {
            var a=mapper.find(name);
            if(a==null) throw new UsernameNotFoundException("账号无效");
            return User.withUsername(a.username()).password(a.hash()).roles("ADMIN").disabled(a.enabled()!=1).build();
        };
    }
    @Bean ApplicationRunner bootstrap(AdminMapper db,BCryptPasswordEncoder encoder,
            @Value("${DEMO_ADMIN_NAME:demo}") String name,@Value("${DEMO_ADMIN_PASSWORD:}") String password){
        return args -> {
            if(!password.isBlank() && db.exists(name)==0){
                if(password.length()<12 || password.getBytes(java.nio.charset.StandardCharsets.UTF_8).length>72)
                    throw new IllegalArgumentException("初始密码须至少12字符且不超过72字节");
                db.create(name,encoder.encode(password));
            }
        };
    }
    private void json(HttpServletResponse r,ObjectMapper om,int status,String msg)throws IOException {
        r.setStatus(status); r.setContentType("application/json;charset=UTF-8");
        om.writeValue(r.getWriter(),new Result<>(status==200?0:status,msg,null));
    }
    @Bean SecurityFilterChain security(HttpSecurity http,AdminMapper db,ObjectMapper om)throws Exception{
        http.authorizeHttpRequests(a->a
            .requestMatchers("/api/admin/auth/login").permitAll()
            .requestMatchers("/api/admin/**").access((supplier,ctx)->{
                var auth=supplier.get();
                var u=auth!=null && auth.getAuthorities().stream().anyMatch(x->x.getAuthority().equals("ROLE_ADMIN"))?db.find(auth.getName()):null;
                return new AuthorizationDecision(u!=null && u.enabled()==1);
            }).anyRequest().permitAll())
            .formLogin(f->f.loginProcessingUrl("/api/admin/auth/login")
                .successHandler((q,r,a)->{db.loginTime(a.getName());json(r,om,200,"登录成功");})
                .failureHandler((q,r,e)->json(r,om,401,"账号或密码无效，或账号已停用")))
            .logout(l->l.logoutUrl("/api/admin/auth/logout").invalidateHttpSession(true).deleteCookies("JSESSIONID")
                .logoutSuccessHandler((q,r,a)->json(r,om,200,"已退出")))
            .exceptionHandling(e->e.authenticationEntryPoint((q,r,x)->json(r,om,401,"请先登录"))
                .accessDeniedHandler((q,r,x)->json(r,om,403,"权限不足或安全令牌已失效，请刷新重试")))
            .requestCache(c->c.disable());
        return http.build();
    }
}
