package campus.controller;

import org.springframework.stereotype.Controller;
import org.springframework.web.bind.annotation.GetMapping;
@Controller
public class Routes {
    @GetMapping({"/login","/admin","/admin/{*path}","/act/{no}","/signup/{no}","/checkin/{no}"})
    public String page(){return "forward:/index.html";}
}
