module test_client;

import std.algorithm.searching : canFind;
import std.conv : to;
import std.exception : enforce;
import std.json;
import std.socket : InternetAddress, TcpSocket;
import std.stdio : writeln;
import stablecoin_hot_submit;

Transport stub(int status, string body)
{
    return (string url, string auth, string payload, long timeoutMs) =>
        TransportResult(status, body);
}

StablecoinHotException errorOf(void delegate() action)
{
    try
        action();
    catch (StablecoinHotException e)
        return e;
    return null;
}

void main()
{
    auto acme = parseJSON(`{
        "name":"Acme",
        "tagline":"Pay bills with USDC.",
        "website":"https://acme.test",
        "categories":["payments"],
        "contact_email":"a@acme.test"
    }`);

    // Success with an injected transport.
    string seenUrl, seenAuth, seenBody;
    Transport recorder = (string url, string auth, string body, long timeoutMs) {
        seenUrl = url;
        seenAuth = auth;
        seenBody = body;
        return TransportResult(200,
            `{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}`);
    };
    auto result = new SubmitClient("sh_dir_test", defaultBaseUrl, 15_000, recorder).submit(acme);
    enforce(result.redirect == "/directory/submit/thanks/", "redirect mismatch");
    enforce(result.submissionId == "sub_1", "submission id mismatch");
    enforce(seenUrl == "https://stablecoin.hot/api/v1/submit", "url mismatch");
    enforce(seenAuth == "Bearer sh_dir_test", "auth mismatch");
    enforce(seenBody.canFind(`"name":"Acme"`), "body mismatch");

    // API error mapping.
    auto limited = errorOf({
        new SubmitClient("t", defaultBaseUrl, 15_000, stub(429, `{"error":"rate_limited"}`)).submit(acme);
    });
    enforce(limited !is null && limited.status == 429 && limited.code == "rate_limited", "rate limit not mapped");

    auto invalid = errorOf({
        new SubmitClient("t", defaultBaseUrl, 15_000,
            stub(400, `{"error":"invalid_payload","issues":[{"path":"name"}]}`)).submit(acme);
    });
    enforce(invalid !is null && invalid.code == "invalid_payload" && invalid.issues.length == 1, "issues not mapped");

    auto html = errorOf({ new SubmitClient("t", defaultBaseUrl, 15_000, stub(502, "<html>")).submit(acme); });
    enforce(html !is null && html.code == "http_502", "non-JSON error not mapped");

    auto empty = errorOf({ new SubmitClient("t", defaultBaseUrl, 15_000, stub(200, "")).submit(acme); });
    enforce(empty !is null && empty.code == "invalid_response", "empty 2xx not rejected");

    Transport throwing = (string u, string a, string b, long t) {
        throw new Exception("boom");
    };
    auto broken = errorOf({ new SubmitClient("t", defaultBaseUrl, 15_000, throwing).submit(acme); });
    enforce(broken !is null && broken.code == "network_error" && broken.status == 0, "transport error not mapped");

    // Default transport against local sockets.
    auto probe = new TcpSocket();
    probe.bind(new InternetAddress("127.0.0.1", InternetAddress.PORT_ANY));
    immutable closedPort = (cast(InternetAddress) probe.localAddress).port;
    probe.close();
    auto refused = errorOf({
        new SubmitClient("t", "http://127.0.0.1:" ~ closedPort.to!string).submit(acme);
    });
    enforce(refused !is null && refused.code == "network_error" && refused.status == 0, "connection refused not mapped");

    auto silent = new TcpSocket();
    silent.bind(new InternetAddress("127.0.0.1", InternetAddress.PORT_ANY));
    silent.listen(1);
    immutable silentPort = (cast(InternetAddress) silent.localAddress).port;
    auto slow = errorOf({
        new SubmitClient("t", "http://127.0.0.1:" ~ silentPort.to!string, 300).submit(acme);
    });
    silent.close();
    enforce(slow !is null && slow.code == "timeout", "timeout not mapped");

    // Argument validation.
    enforce(errorOf({ new SubmitClient("  "); }).code == "missing_token", "missing token not rejected");
    enforce(errorOf({ new SubmitClient("t", defaultBaseUrl, 0); }).code == "invalid_argument", "timeout not validated");
    enforce(errorOf({ new SubmitClient("t", "ftp://x"); }).code == "invalid_argument", "scheme not validated");
    enforce(errorOf({ new SubmitClient("t", "https://"); }).code == "invalid_argument", "host not validated");
    enforce(errorOf({ new SubmitClient("t").submit(parseJSON("[1]")); }).code == "invalid_payload", "payload not validated");

    writeln("d sdk tests passed");
}
