package hot.stablecoin.submit

import com.sun.net.httpserver.HttpServer
import java.net.InetSocketAddress
import java.net.ServerSocket
import java.nio.charset.StandardCharsets
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

class SubmitClientTest {
    private val acme = mapOf(
        "name" to "Acme", "tagline" to "Pay bills with USDC.", "website" to "https://acme.test",
        "categories" to listOf("payments"), "contact_email" to "a@acme.test",
    )

    private fun <T> withServer(
        status: Int,
        body: String,
        delayMs: Long = 0,
        block: (baseUrl: String, seen: MutableMap<String, String>) -> T,
    ): T {
        val seen = mutableMapOf<String, String>()
        val server = HttpServer.create(InetSocketAddress("127.0.0.1", 0), 0)
        server.createContext("/api/v1/submit") { exchange ->
            seen["method"] = exchange.requestMethod
            seen["auth"] = exchange.requestHeaders.getFirst("Authorization") ?: ""
            seen["contentType"] = exchange.requestHeaders.getFirst("Content-Type") ?: ""
            seen["body"] = String(exchange.requestBody.readAllBytes(), StandardCharsets.UTF_8)
            if (delayMs > 0) Thread.sleep(delayMs)
            val bytes = body.toByteArray()
            exchange.responseHeaders.add("Content-Type", "application/json")
            exchange.sendResponseHeaders(status, bytes.size.toLong())
            exchange.responseBody.use { it.write(bytes) }
        }
        server.start()
        try {
            return block("http://127.0.0.1:${server.address.port}/", seen)
        } finally {
            server.stop(0)
        }
    }

    @Test
    fun submitsWithBearerToken() = withServer(
        200, """{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}""",
    ) { base, seen ->
        val result = SubmitClient(" sh_dir_test ", base).submit(acme)
        assertEquals(SubmitResult("/directory/submit/thanks/", "sub_1"), result)
        assertEquals("POST", seen["method"])
        assertEquals("Bearer sh_dir_test", seen["auth"])
        assertEquals("application/json", seen["contentType"])
        assertTrue(seen.getValue("body").contains("\"name\":\"Acme\""))
        assertTrue(seen.getValue("body").contains("\"categories\":[\"payments\"]"))
    }

    @Test
    fun mapsRateLimitErrors() = withServer(429, """{"error":"rate_limited"}""") { base, _ ->
        val ex = assertFailsWith<StablecoinHotException> { SubmitClient("t", base).submit(acme) }
        assertEquals(429, ex.status)
        assertEquals("rate_limited", ex.code)
    }

    @Test
    fun mapsValidationIssues() = withServer(
        400, """{"error":"invalid_payload","issues":[{"path":"name"}]}""",
    ) { base, _ ->
        val ex = assertFailsWith<StablecoinHotException> { SubmitClient("t", base).submit(acme) }
        assertEquals("invalid_payload", ex.code)
        assertEquals(1, ex.issues.size)
    }

    @Test
    fun mapsNonJsonAndInvalidSuccessBodies() {
        val client = SubmitClient("t")
        assertEquals("http_502", assertFailsWith<StablecoinHotException> { client.parseResponse(502, "<html>") }.code)
        assertEquals("invalid_response", assertFailsWith<StablecoinHotException> { client.parseResponse(200, "") }.code)
        assertEquals(
            "invalid_response",
            assertFailsWith<StablecoinHotException> { client.parseResponse(200, """{"redirect":""}""") }.code,
        )
        assertEquals("", client.parseResponse(200, """{"redirect":"/x"}""").submissionId)
    }

    @Test
    fun mapsTimeouts() = withServer(200, """{"redirect":"/x"}""", delayMs = 1_000) { base, _ ->
        val ex = assertFailsWith<StablecoinHotException> { SubmitClient("t", base, timeoutMs = 100).submit(acme) }
        assertEquals("timeout", ex.code)
        assertEquals(0, ex.status)
    }

    @Test
    fun mapsConnectionFailures() {
        val port = ServerSocket(0).use { it.localPort }
        val ex = assertFailsWith<StablecoinHotException> {
            SubmitClient("t", "http://127.0.0.1:$port").submit(acme)
        }
        assertEquals("network_error", ex.code)
    }

    @Test
    fun validatesArguments() {
        assertFailsWith<IllegalArgumentException> { SubmitClient("  ") }
        assertFailsWith<IllegalArgumentException> { SubmitClient("t", "ftp://x") }
        assertFailsWith<IllegalArgumentException> { SubmitClient("t", timeoutMs = 0) }
        assertFailsWith<IllegalArgumentException> { SubmitClient("t", "https://bad host") }
    }

    @Test
    fun miniJsonRejectsMalformedInput() {
        assertNull(MiniJson.parse("""{"a":"\u12"}"""))
        assertNull(MiniJson.parse("""{"a":"x\"""))
        assertNull(MiniJson.parse("""{"a":1} trailing"""))
        assertNull(MiniJson.parse("-"))
        assertEquals(mapOf("a" to "\u00e9"), MiniJson.parse("""{"a":"\u00e9"}"""))
        assertEquals("""{"n":null,"s":"a\"b"}""", MiniJson.stringify(mapOf("n" to Double.NaN, "s" to "a\"b")))
    }

    @Test
    fun liveApiRejectsInvalidToken() {
        val ex = assertFailsWith<StablecoinHotException> { SubmitClient("sh_dir_invalid").submit(acme) }
        assertEquals(401, ex.status)
        assertEquals("invalid_token", ex.code)
    }
}
