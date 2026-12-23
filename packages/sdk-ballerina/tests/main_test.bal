import ballerina/http;
import ballerina/lang.runtime;
import ballerina/test;

isolated function listing(string name) returns SubmitPayload => {
    name,
    tagline: "Pay bills with USDC.",
    website: "https://acme.test",
    categories: ["payments"],
    contact_email: "a@acme.test"
};

final SubmitPayload & readonly acme = listing("Acme").cloneReadOnly();

isolated string lastAuth = "";
isolated string lastBody = "";

service /api/v1 on new http:Listener(19451) {
    isolated resource function post submit(http:Request req) returns http:Response|error {
        string auth = check req.getHeader("Authorization");
        json body = check req.getJsonPayload();
        lock {
            lastAuth = auth;
        }
        lock {
            lastBody = body.toJsonString();
        }
        http:Response res = new;
        string name = check body.name;
        if name == "limited" {
            res.statusCode = 429;
            res.setJsonPayload({"error": "rate_limited"});
        } else if name == "slow" {
            runtime:sleep(2);
            res.setJsonPayload({redirect: "/x"});
        } else {
            res.setJsonPayload({redirect: "/directory/submit/thanks/", submission_id: "sub_1"});
        }
        return res;
    }
}

function expectError(SubmitResult|SubmitError result, int status, string code) {
    if result is SubmitError {
        test:assertEquals([result.status, result.code], [status, code]);
    } else {
        test:assertFail("expected " + code);
    }
}

@test:Config {}
function rejectsInvalidArguments() {
    test:assertTrue(new Client("   ") is error, "blank token must be rejected");
    test:assertTrue(new Client("t", "ftp://x") is error, "non-http base URL must be rejected");
    test:assertTrue(new Client("t", timeoutSeconds = 0d) is error, "non-positive timeout must be rejected");
}

@test:Config {}
function submitsWithBearerToken() returns error? {
    Client c = check new (" sh_dir_test ", "http://localhost:19451/");
    SubmitResult|SubmitError result = c->submit(acme);
    test:assertEquals(result, <SubmitResult>{redirect: "/directory/submit/thanks/", submission_id: "sub_1"});
    lock {
        test:assertEquals(lastAuth, "Bearer sh_dir_test");
    }
    lock {
        test:assertEquals(lastBody, acme.toJsonString());
    }
}

@test:Config {}
function mapsRateLimit() returns error? {
    Client c = check new ("t", "http://localhost:19451");
    SubmitResult|SubmitError result = c->submit(listing("limited"));
    expectError(result, 429, "rate_limited");
}

@test:Config {}
function mapsTimeout() returns error? {
    Client c = check new ("t", "http://localhost:19451", 0.5d);
    SubmitResult|SubmitError result = c->submit(listing("slow"));
    expectError(result, 0, "timeout");
}

@test:Config {}
function mapsConnectionRefused() returns error? {
    Client c = check new ("t", "http://localhost:1");
    SubmitResult|SubmitError result = c->submit(acme);
    expectError(result, 0, "network_error");
}

@test:Config {}
function parsesResponses() {
    test:assertEquals(parseResponse(200, "{\"redirect\":\"/x\"}"), <SubmitResult>{redirect: "/x"});
    expectError(parseResponse(502, "<html>"), 502, "http_502");
    expectError(parseResponse(200, ""), 200, "invalid_response");
    expectError(parseResponse(200, "{\"redirect\":\"\"}"), 200, "invalid_response");
    SubmitResult|SubmitError invalid = parseResponse(400, "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}");
    if invalid is SubmitError {
        test:assertEquals([invalid.code, invalid.issues.length()], ["invalid_payload", 1]);
    } else {
        test:assertFail("expected invalid_payload");
    }
}

@test:Config {}
function liveApiRejectsInvalidToken() returns error? {
    Client c = check new ("sh_dir_invalid");
    SubmitResult|SubmitError result = c->submit(acme);
    expectError(result, 401, "invalid_token");
}
