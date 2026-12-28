package campus.util;

import campus.common.Problem;
import java.time.Clock;
import java.nio.charset.StandardCharsets;
import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.security.*;
import java.util.Base64;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class CheckinToken {
    private final byte[] key;
    private final Clock clock;
    public CheckinToken(Clock clock,@Value("${CHECKIN_SECRET:}") String secret){
        this.clock=clock;
        if(secret.isEmpty()){key=new byte[32];new SecureRandom().nextBytes(key);}
        else {key=secret.getBytes(StandardCharsets.UTF_8);if(key.length<32)throw new IllegalArgumentException("签到密钥至少32字节");}
    }
    public record Ticket(String token,long serverTime,long expiresAt){}
    public Ticket issue(String no){
        long ms=clock.millis(), window=Math.floorDiv(ms,30000);
        return new Ticket(window+"."+Base64.getUrlEncoder().withoutPadding().encodeToString(sign(no,window)),ms,(window+1)*30000);
    }
    private byte[] sign(String no,long window){
        try{
            Mac mac=Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(key,"HmacSHA256"));
            return mac.doFinal(("checkin\n"+no+"\n"+window).getBytes(StandardCharsets.US_ASCII));
        }catch(GeneralSecurityException e){throw new IllegalStateException(e);}
    }
    public void verify(String no,String token){
        // 只接受当前窗口，签名绑定活动和用途；同一窗口内允许不同参与人使用。
        var expected=issue(no).token();
        if(token==null || !MessageDigest.isEqual(expected.getBytes(StandardCharsets.US_ASCII),token.getBytes(StandardCharsets.UTF_8)))
            throw new Problem(400,"二维码已过期或无效，请重新扫描现场二维码");
    }
}
