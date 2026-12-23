package hot.stablecoin.submit

import java.io.IOException
import java.net.URI
import java.net.http.HttpClient
import java.net.http.HttpRequest
import java.net.http.HttpResponse
import java.net.http.HttpTimeoutException
import java.time.Duration

/**
 * Error raised by [SubmitClient.submit].
 *
 * [status] is the HTTP status (0 for network/timeout failures), [code] the API
 * error code (`invalid_token`, `rate_limited`, `invalid_payload`, ...), [issues]
 * the validation issues sent with `invalid_payload` and [rawBody] the raw response.
 */
public class StablecoinHotException(
    message: String,
    public val status: Int = 0,
    public val code: String = "request_failed",
    public val issues: List<Any?> = emptyList(),
    public val rawBody: String = "",
    cause: Throwable? = null,
) : Exception(message, cause)

public data class SubmitResult(
    public val redirect: String,
    public val submissionId: String,
)

/**
 * Kotlin/JVM client for `POST https://stablecoin.hot/api/v1/submit`.
 *
 * Homepage: https://stablecoin.hot
 * Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
 *
 * Uses the JDK [HttpClient]: TLS certificates are verified by the JVM trust store,
 * the system proxy selector is honoured and redirects are never followed.
 */
public class SubmitClient(
    token: String,
    baseUrl: String = DEFAULT_BASE_URL,
    private val timeoutMs: Long = DEFAULT_TIMEOUT_MS,
    http: HttpClient? = null,
) {
    public companion object {
        public const val DEFAULT_BASE_URL: String = "https://stablecoin.hot"
        public const val DEFAULT_TIMEOUT_MS: Long = 15_000L
        private const val USER_AGENT = "stablecoin-hot-submit-kotlin/0.1.0"
    }

    private val token: String = token.trim()
    private val endpoint: URI
    private val http: HttpClient

    init {
        require(this.token.isNotEmpty()) { "A stablecoin.hot API token is required." }
        require(timeoutMs > 0) { "timeoutMs must be positive." }
        val normalizedBase = baseUrl.trim().trimEnd('/')
        require(normalizedBase.startsWith("https://") || normalizedBase.startsWith("http://")) {
            "baseUrl must start with http:// or https://."
        }
        endpoint = try {
            URI.create("$normalizedBase/api/v1/submit")
        } catch (e: IllegalArgumentException) {
            throw IllegalArgumentException("baseUrl is not a valid URL.", e)
        }
        this.http = http ?: HttpClient.newBuilder()
            .connectTimeout(Duration.ofMillis(timeoutMs))
            .followRedirects(HttpClient.Redirect.NEVER)
            .build()
    }

    /** Submits [payload] and returns the accepted submission, or throws [StablecoinHotException]. */
    public fun submit(payload: Map<String, Any?>): SubmitResult {
        val request = HttpRequest.newBuilder(endpoint)
            .timeout(Duration.ofMillis(timeoutMs))
            .header("Authorization", "Bearer $token")
            .header("Content-Type", "application/json")
            .header("Accept", "application/json")
            .header("User-Agent", USER_AGENT)
            .POST(HttpRequest.BodyPublishers.ofString(MiniJson.stringify(payload)))
            .build()

        val response = try {
            http.send(request, HttpResponse.BodyHandlers.ofString())
        } catch (e: HttpTimeoutException) {
            throw StablecoinHotException("Request timed out.", 0, "timeout", cause = e)
        } catch (e: IOException) {
            throw StablecoinHotException("Could not reach stablecoin.hot: ${e.message}", 0, "network_error", cause = e)
        } catch (e: InterruptedException) {
            Thread.currentThread().interrupt()
            throw StablecoinHotException("Request was interrupted.", 0, "network_error", cause = e)
        }
        return parseResponse(response.statusCode(), response.body() ?: "")
    }

    internal fun parseResponse(status: Int, raw: String): SubmitResult {
        val decoded = MiniJson.parse(raw) as? Map<*, *>
        if (status !in 200..299) {
            val code = (decoded?.get("error") as? String)?.takeIf { it.isNotEmpty() } ?: "http_$status"
            val issues = decoded?.get("issues") as? List<*> ?: emptyList<Any?>()
            throw StablecoinHotException("Submission failed: $code", status, code, issues, raw)
        }
        val redirect = decoded?.get("redirect") as? String
        if (redirect.isNullOrEmpty()) {
            throw StablecoinHotException("Unexpected response from the submit API.", status, "invalid_response", rawBody = raw)
        }
        val submissionId = decoded["submission_id"] as? String ?: ""
        return SubmitResult(redirect, submissionId)
    }
}
