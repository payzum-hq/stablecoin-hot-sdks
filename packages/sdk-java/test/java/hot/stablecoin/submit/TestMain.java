package hot.stablecoin.submit;

import com.sun.net.httpserver.HttpServer;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.List;
import java.util.concurrent.atomic.AtomicReference;

public final class TestMain {
    public static void main(String[] args) throws Exception {
        AtomicReference<String> auth = new AtomicReference<>();
        AtomicReference<String> body = new AtomicReference<>();
        HttpServer server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/api/v1/submit", exchange -> {
            auth.set(exchange.getRequestHeaders().getFirst("Authorization"));
            body.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            byte[] response = "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}"
                    .getBytes(StandardCharsets.UTF_8);
            exchange.getResponseHeaders().add("Content-Type", "application/json");
            exchange.sendResponseHeaders(200, response.length);
            try (OutputStream out = exchange.getResponseBody()) { out.write(response); }
        });
        server.start();
        try {
            String base = "http://127.0.0.1:" + server.getAddress().getPort();
            SubmitClient client = new SubmitClient("sh_dir_test", base, null, null);
            SubmitResult result = client.submit(SubmissionPayload.builder()
                    .name("Acme").tagline("Pay bills with USDC.").website("https://acme.test")
                    .categories(List.of("payments")).contactEmail("founder@acme.test").build());
            if (!"/directory/submit/thanks/".equals(result.redirect())) throw new AssertionError("redirect");
            if (!"sub_1".equals(result.submissionId())) throw new AssertionError("submissionId");
            if (!"Bearer sh_dir_test".equals(auth.get())) throw new AssertionError("auth: " + auth.get());
            if (!body.get().contains("\"name\":\"Acme\"")) throw new AssertionError("body: " + body.get());
        } finally {
            server.stop(0);
        }
        System.out.println("java sdk tests passed");
    }
}
