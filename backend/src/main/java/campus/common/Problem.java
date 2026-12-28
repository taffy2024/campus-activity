package campus.common;

public class Problem extends RuntimeException {
    public final int status;
    public Problem(int status,String message) { super(message); this.status=status; }
    public static void require(boolean condition,String message) {
        if (!condition) throw new Problem(400,message);
    }
}
