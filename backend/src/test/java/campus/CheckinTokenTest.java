package campus;
import campus.util.CheckinToken;
import campus.common.Problem;
import org.junit.jupiter.api.Test;
import java.time.*;
import static org.junit.jupiter.api.Assertions.*;

class CheckinTokenTest {
    private CheckinToken at(long ms){
        return new CheckinToken(Clock.fixed(Instant.ofEpochMilli(ms),ZoneOffset.UTC),"test-fixture-key-used-only-for-unit-tests");
    }
    @Test void currentWindowIncludesItsLastMillisecond(){
        String token=at(30000).issue("ABC00001").token();
        assertDoesNotThrow(()->at(59999).verify("ABC00001",token));
        assertThrows(Problem.class,()->at(60000).verify("ABC00001",token));
    }
    @Test void activityAndPurposeAreBound(){
        String token=at(31000).issue("ABC00001").token();
        assertThrows(Problem.class,()->at(31000).verify("ABC00002",token));
        assertThrows(Problem.class,()->at(31000).verify("ABC00001","signup."+token));
        assertThrows(Problem.class,()->at(31000).verify("ABC00001",null));
    }
}
