package campus.util;

import org.springframework.stereotype.Component;
import org.springframework.beans.factory.annotation.Value;
import java.net.URI;
import com.google.zxing.*;
import com.google.zxing.qrcode.QRCodeWriter;
import com.google.zxing.client.j2se.MatrixToImageWriter;
import java.io.ByteArrayOutputStream;
@Component
public class PublicLinks {
    public final String base;
    public PublicLinks(@Value("${PUBLIC_BASE_URL}") String url){
        URI u=URI.create(url);
        if(!java.util.Set.of("http","https").contains(u.getScheme()) || u.getHost()==null || u.getUserInfo()!=null || u.getQuery()!=null || u.getFragment()!=null || !java.util.Set.of("","/").contains(u.getPath()))
            throw new IllegalArgumentException("PUBLIC_BASE_URL 需要协议、主机及可选端口");
        base=url.replaceAll("/$","");
    }
    public byte[] png(String url){
        try(var out=new ByteArrayOutputStream()){
            var matrix=new QRCodeWriter().encode(url,BarcodeFormat.QR_CODE,420,420);
            MatrixToImageWriter.writeToStream(matrix,"PNG",out);
            return out.toByteArray();
        }catch(Exception e){throw new IllegalStateException("二维码生成失败",e);}
    }
}
