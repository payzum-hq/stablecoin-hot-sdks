// Ballerina SDK for https://stablecoin.hot
// Homepage: https://stablecoin.hot
// Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

import ballerina/http;

# Default API host.
public const DEFAULT_BASE_URL = "https://stablecoin.hot";

const USER_AGENT = "stablecoin-hot-submit-ballerina/0.1.0";

# Listing submitted to `POST /api/v1/submit`.
#
# + name - Business or product name
# + tagline - One-line description
# + website - Public website URL
# + categories - Directory category slugs
# + contact_email - Contact email for the review team
# + chains - Supported chain slugs
# + stablecoins - Supported stablecoin slugs
# + country - ISO 3166-1 alpha-2 country code
# + geo_focus - Regions served
# + twitter - X/Twitter handle or URL
# + github - GitHub organisation URL
# + docs - Documentation URL
# + tier_requested - Listing tier (`free`, `featured`, ...)
# + billing_period - Billing period for paid tiers
# + payment_provider - Payment provider for paid tiers
# + featured_scope_slug - Scope for featured placement
public type SubmitPayload record {|
    string name;
    string tagline;
    string website;
    string[] categories;
    string contact_email;
    string[] chains?;
    string[] stablecoins?;
    string country?;
    string[] geo_focus?;
    string twitter?;
    string github?;
    string docs?;
    string tier_requested?;
    string billing_period?;
    string payment_provider?;
    string featured_scope_slug?;
|};

# Accepted submission.
#
# + redirect - Path of the confirmation page
# + submission_id - Identifier of the queued submission (empty when absent)
public type SubmitResult record {|
    string redirect;
    string submission_id = "";
|};

# API, network or timeout failure.
#
# + status - HTTP status, or 0 for network/timeout failures
# + code - API error code (`invalid_token`, `rate_limited`, `invalid_payload`, ...)
# + issues - Validation issues sent with `invalid_payload`
# + body - Raw response body or a human-readable message
public type SubmitError record {|
    int status;
    string code;
    json[] issues = [];
    string body;
|};

# Client for the stablecoin.hot submit API. HTTPS certificates are verified
# against the JVM trust store and redirects are not followed.
public isolated client class Client {
    private final http:Client httpClient;
    private final string token;

    # Creates a client.
    #
    # + token - API token created at https://stablecoin.hot/developers/
    # + baseUrl - API host
    # + timeoutSeconds - Request timeout in seconds
    # + return - An error for a blank token, a non-http(s) base URL or a non-positive timeout
    public isolated function init(string token, string baseUrl = DEFAULT_BASE_URL,
            decimal timeoutSeconds = 15d) returns error? {
        string trimmed = token.trim();
        if trimmed.length() == 0 {
            return error("A stablecoin.hot API token is required.");
        }
        if timeoutSeconds <= 0d {
            return error("timeoutSeconds must be positive.");
        }
        string normalized = baseUrl.trim();
        while normalized.endsWith("/") {
            normalized = normalized.substring(0, normalized.length() - 1);
        }
        if !normalized.startsWith("https://") && !normalized.startsWith("http://") {
            return error("baseUrl must start with http:// or https://.");
        }
        self.token = trimmed;
        self.httpClient = check new (normalized, {timeout: timeoutSeconds, followRedirects: {enabled: false}});
    }

    # Submits a listing.
    #
    # + payload - Listing to submit
    # + return - The accepted submission or a `SubmitError`
    remote isolated function submit(SubmitPayload payload) returns SubmitResult|SubmitError {
        http:Request request = new;
        request.setJsonPayload(payload.toJson());
        request.setHeader("Authorization", "Bearer " + self.token);
        request.setHeader("Accept", "application/json");
        request.setHeader("User-Agent", USER_AGENT);

        http:Response|http:ClientError response = self.httpClient->post("/api/v1/submit", request);
        if response is http:IdleTimeoutError {
            return {status: 0, code: "timeout", body: "Request timed out."};
        }
        if response is http:ClientError {
            return {status: 0, code: "network_error", body: "Could not reach stablecoin.hot: " + response.message()};
        }
        string|error text = response.getTextPayload();
        return parseResponse(response.statusCode, text is string ? text : "");
    }
}

# Maps an HTTP status and raw body to the SDK result.
#
# + status - HTTP status code
# + raw - Raw response body
# + return - The accepted submission or a `SubmitError`
public isolated function parseResponse(int status, string raw) returns SubmitResult|SubmitError {
    json|error parsed = raw.fromJsonString();
    map<json> decoded = parsed is map<json> ? parsed : {};

    if status >= 200 && status < 300 {
        json redirect = decoded["redirect"];
        if redirect is string && redirect.length() > 0 {
            json id = decoded["submission_id"];
            return {redirect, submission_id: id is string ? id : ""};
        }
        return {status, code: "invalid_response", body: raw};
    }

    json errField = decoded["error"];
    json issuesField = decoded["issues"];
    return {
        status,
        code: errField is string && errField.length() > 0 ? errField : "http_" + status.toString(),
        issues: issuesField is json[] ? issuesField : [],
        body: raw
    };
}
