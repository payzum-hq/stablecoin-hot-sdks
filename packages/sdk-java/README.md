# stablecoin-hot-submit (Java)

Java SDK for submitting listings to [stablecoin.hot](https://stablecoin.hot) with
an API token. Zero external dependencies (JDK 17 `HttpClient`).

- Homepage: https://stablecoin.hot
- Source: https://github.com/payzum-hq/stablecoin-hot-sdks · https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
- Token portal: https://stablecoin.hot/developers/

## Usage

Maven coordinates (after publishing to Maven Central):

```xml
<dependency>
  <groupId>hot.stablecoin</groupId>
  <artifactId>submit-sdk</artifactId>
  <version>0.1.0</version>
</dependency>
```

```java
import hot.stablecoin.submit.*;
import java.util.List;

public class Example {
    public static void main(String[] args) throws Exception {
        SubmitClient client = new SubmitClient(System.getenv("STABLECOIN_HOT_TOKEN"));
        SubmitResult result = client.submit(SubmissionPayload.builder()
            .name("Acme")
            .tagline("Pay bills with USDC.")
            .website("https://acme.example")
            .categories(List.of("payments"))
            .chains(List.of("base"))
            .stablecoins(List.of("usdc"))
            .country("AR")
            .geoFocus(List.of("LATAM"))
            .contactEmail("founder@acme.example")
            .tierRequested("free")
            .build());
        System.out.println(result.redirect() + " " + result.submissionId());
    }
}
```
