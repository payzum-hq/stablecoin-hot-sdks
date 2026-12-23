package hot.stablecoin.submit;

public class StablecoinHotException extends Exception {
    private static final long serialVersionUID = 1L;

    private final int statusCode;
    private final String code;
    private final String rawBody;

    public StablecoinHotException(String message, int statusCode, String code, String rawBody) {
        super(message);
        this.statusCode = statusCode;
        this.code = code;
        this.rawBody = rawBody;
    }

    public int statusCode() { return statusCode; }
    public String code() { return code; }
    public String rawBody() { return rawBody; }
}
