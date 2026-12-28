package campus.dto;

import java.time.LocalDateTime;
import jakarta.validation.constraints.*;

public record ActivityForm(@NotBlank @Size(max=100) String title, @NotNull Integer typeId,
    @NotBlank @Size(max=500) String summary, @Size(max=14000) String content,
    @NotBlank @Size(max=200) String location, @NotNull LocalDateTime startTime,
    @NotNull LocalDateTime endTime, @NotNull LocalDateTime signupDeadline,
    @NotNull @Positive Integer capacity, @Size(max=500) String liveUrl, Integer version) {}
