package campus.dto;

import jakarta.validation.constraints.*;
public class Participation {
    public record Signup(@NotBlank @Size(max=50) String name,@NotNull @Pattern(regexp="1[3-9][0-9]{9}",message="手机号格式不正确") String phone,@NotNull Integer collegeId){}
    public record Checkin(@NotNull @Pattern(regexp="1[3-9][0-9]{9}",message="手机号格式不正确") String phone,@NotBlank @Size(max=160) String token){}
}
