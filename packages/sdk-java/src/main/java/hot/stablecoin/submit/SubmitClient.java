package hot.stablecoin.submit;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;
import java.util.Map;

public final class SubmitClient {
    public static final String DEFAULT_BASE_URL = "https://stablecoin.hot";
    private static final String USER_AGENT = "stablecoin-hot-submit-java/0.1.0";

    private final String token;
    private final String baseUrl;
    private final Duration timeout;
    private final HttpClient http;

    public SubmitClient(String token) {
        this(token, DEFAULT_BASE_URL, Duration.ofSeconds(15), null);
    }

    public SubmitClient(String token, String baseUrl, Duration timeout, HttpClient httpClient) {
        if (token == null || token.isBlank()) throw new IllegalArgumentException("A stablecoin.hot API token is required.");
        this.token = token.trim();
        this.baseUrl = (baseUrl == null || baseUrl.isBlank() ? DEFAULT_BASE_URL : baseUrl).replaceAll("/+$", "");
        this.timeout = timeout == null ? Duration.ofSeconds(15) : timeout;
        this.http = httpClient != null ? httpClient : HttpClient.newBuilder().connectTimeout(this.timeout).build();
    }

    public SubmitResult submit(SubmissionPayload payload) throws StablecoinHotException, InterruptedException {
        if (payload == null) throw new IllegalArgumentException("payload is required");
        HttpRequest request = HttpRequest.newBuilder(URI.create(baseUrl + "/api/v1/submit"))
                .timeout(timeout)
                .header("Authorization", "Bearer " + token)
                .header("Content-Type", "application/json")
                .header("Accept", "application/json")
                .header("User-Agent", USER_AGENT)
                .POST(HttpRequest.BodyPublishers.ofString(payload.toJson()))
                .build();
        HttpResponse<String> response;
        try {
            response = http.send(request, HttpResponse.BodyHandlers.ofString());
        } catch (HttpTimeoutException ex) {
            throw new StablecoinHotException("Request timed out.", 0, "timeout", "");
        } catch (IOException ex) {
            throw new StablecoinHotException("Could not reach stablecoin.hot: " + ex.getMessage(), 0, "network_error", "");
        }
        String raw = response.body() == null ? "" : response.body();
        Map<String, Object> body = MiniJson.parseObject(raw);
        int status = response.statusCode();
        if (status < 200 || status >= 300) {
            Object error = body.get("error");
            String code = error instanceof String s && !s.isEmpty() ? s : "http_" + status;
            throw new StablecoinHotException("Submission failed: " + code, status, code, raw);
        }
        Object redirect = body.get("redirect");
        if (!(redirect instanceof String redirectUrl) || redirectUrl.isEmpty()) {
            throw new StablecoinHotException("Unexpected response from the submit API.", status, "invalid_response", raw);
        }
        Object id = body.get("submission_id");
        return new SubmitResult(redirectUrl, id instanceof String s ? s : "");
    }
}
