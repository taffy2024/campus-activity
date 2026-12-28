import javax.imageio.ImageIO;
import java.io.File;
import java.nio.file.*;
import com.google.zxing.*;
import com.google.zxing.common.HybridBinarizer;
import com.google.zxing.client.j2se.BufferedImageLuminanceSource;
/** 对实际 HTTP 返回的图像解码，并逐字符比对可信配置产生的预期 URL。 */
class DecodeQr {
    public static void main(String[] args)throws Exception {
        var image=ImageIO.read(new File(args[0]));
        var bitmap=new BinaryBitmap(new HybridBinarizer(new BufferedImageLuminanceSource(image)));
        String value=new MultiFormatReader().decode(bitmap).getText();
        if(!value.equals(Files.readString(Path.of(args[1]))))throw new AssertionError("Decoded URL mismatch");
        System.out.println("PASS decoded PNG matches expected URL");
    }
}
