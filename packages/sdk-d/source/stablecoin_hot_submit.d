/// D SDK for submitting listings to https://stablecoin.hot with an API token.
/// Homepage: https://stablecoin.hot
/// Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
module stablecoin_hot_submit;

import core.time : msecs;
import std.algorithm.searching : startsWith;
import std.conv : to;
import std.encoding : sanitize;
import std.functional : toDelegate;
import std.json;
import std.net.curl : CurlException, CurlTimeoutException, HTTP;
import std.string : assumeUTF, strip, stripRight;

enum string defaultBaseUrl = "https://stablecoin.hot";
private enum string userAgent = "stablecoin-hot-submit-d/0.1.0";

struct SubmitResult
{
    string redirect;
    string submissionId;
}

/// `status` is the HTTP status (0 for network/timeout failures), `code` the API
/// error code, `issues` the validation issues sent with `invalid_payload` and
/// `body` the raw response body.
class StablecoinHotException : Exception
{
    int status;
    string code;
    JSONValue[] issues;
    string body;

    this(string message, int status, string code, string body,
         JSONValue[] issues = null)
    {
        super(message);
        this.status = status;
        this.code = code;
        this.body = body;
        this.issues = issues;
    }
}

struct TransportResult
{
    int status;
    string body;
}

/// Injectable HTTP layer (tests, custom proxies). Receives the full
/// `Authorization` header value.
alias Transport = TransportResult delegate(string url, string authHeader,
                                           string body, long timeoutMs);

class SubmitClient
{
    private string _token;
    private string _baseUrl;
    private long _timeoutMs;
    private Transport _transport;

    /// Tokens are created at https://stablecoin.hot/developers/.
    this(string token, string baseUrl = defaultBaseUrl, long timeoutMs = 15_000,
         Transport transport = null)
    {
        _token = token.strip();
        if (_token.length == 0)
            throw new StablecoinHotException(
                "A stablecoin.hot API token is required.", 0, "missing_token", "");
        if (timeoutMs <= 0)
            throw new StablecoinHotException(
                "timeoutMs must be positive.", 0, "invalid_argument", "");
        _baseUrl = baseUrl.strip().stripRight("/");
        immutable schemeLength = _baseUrl.startsWith("https://") ? 8
            : _baseUrl.startsWith("http://") ? 7 : 0;
        if (schemeLength == 0 || _baseUrl.length == schemeLength)
            throw new StablecoinHotException(
                "baseUrl must start with http:// or https://.", 0, "invalid_argument", "");
        _timeoutMs = timeoutMs;
        _transport = transport is null ? toDelegate(&defaultTransport) : transport;
    }

    /// Send one submission to POST /api/v1/submit. Never retries; throws
    /// StablecoinHotException on failure.
    SubmitResult submit(JSONValue payload)
    {
        if (payload.type != JSONType.object)
            throw new StablecoinHotException(
                "Submission payload must be a JSON object.", 0, "invalid_payload", "");
        TransportResult sent;
        try
            sent = _transport(_baseUrl ~ "/api/v1/submit", "Bearer " ~ _token,
                              payload.toString(), _timeoutMs);
        catch (StablecoinHotException e)
            throw e;
        catch (Exception e)
            throw new StablecoinHotException(
                "Could not reach stablecoin.hot: " ~ e.msg, 0, "network_error", "");

        JSONValue decoded = decodeJson(sent.body);
        if (sent.status < 200 || sent.status >= 300)
        {
            string code = stringField(decoded, "error");
            if (code.length == 0)
                code = "http_" ~ to!string(sent.status);
            JSONValue[] issues;
            if (decoded.type == JSONType.object && "issues" in decoded
                && decoded["issues"].type == JSONType.array)
                issues = decoded["issues"].array;
            throw new StablecoinHotException(
                "Submission failed: " ~ code, sent.status, code, sent.body, issues);
        }
        immutable redirect = stringField(decoded, "redirect");
        if (redirect.length == 0)
            throw new StablecoinHotException(
                "Unexpected response from the submit API.", sent.status,
                "invalid_response", sent.body);
        return SubmitResult(redirect, stringField(decoded, "submission_id"));
    }
}

/// Returns a null JSONValue for empty or non-JSON bodies (proxy HTML pages,
/// truncated responses, invalid UTF-8).
private JSONValue decodeJson(string raw)
{
    if (raw.length == 0)
        return JSONValue.init;
    try
        return parseJSON(raw);
    catch (JSONException)
        return JSONValue.init;
    catch (Exception)
        return JSONValue.init;
}

private string stringField(JSONValue decoded, string key)
{
    if (decoded.type != JSONType.object)
        return "";
    auto value = key in decoded;
    return value !is null && value.type == JSONType.string ? value.str : "";
}

private TransportResult defaultTransport(string url, string authHeader,
                                         string body, long timeoutMs)
{
    auto http = HTTP(url);
    http.method = HTTP.Method.post;
    http.addRequestHeader("Authorization", authHeader);
    http.addRequestHeader("Accept", "application/json");
    http.setUserAgent(userAgent);
    http.setPostData(body, "application/json");
    http.operationTimeout = msecs(timeoutMs);
    http.connectTimeout = msecs(timeoutMs);
    // A POST must not be silently replayed elsewhere; surface 3xx to the caller.
    http.maxRedirects = 0;

    int status = 0;
    ubyte[] received;
    http.onReceiveStatusLine = (HTTP.StatusLine line) { status = line.code; };
    http.onReceive = (ubyte[] data) {
        received ~= data;
        return data.length;
    };
    try
        http.perform();
    catch (CurlTimeoutException e)
        throw new StablecoinHotException("Request timed out.", 0, "timeout", "");
    catch (CurlException e)
        throw new StablecoinHotException(
            "Could not reach stablecoin.hot: " ~ e.msg, 0, "network_error", "");
    // Invalid UTF-8 (e.g. a mislabelled proxy page) is replaced rather than
    // passed on as a malformed D string.
    return TransportResult(status, sanitize(assumeUTF(received.idup)));
}
