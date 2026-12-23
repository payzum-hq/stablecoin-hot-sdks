local sdk = require("stablecoin_hot_submit")

local function stub(status, body)
  return function() return status, body end
end

-- success + request shape
local seen
local client, err = sdk.new("sh_dir_test", {
  transport = function(url, headers, body, timeout)
    seen = { url = url, headers = headers, body = body, timeout = timeout }
    return 200, '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}'
  end,
})
assert(client, err)
local result, submit_err = client:submit({
  name = "Acme", tagline = "Pay bills with USDC.", website = "https://acme.test",
  categories = { "payments" }, contact_email = "a@acme.test",
})
assert(result, submit_err and submit_err.message)
assert(result.redirect == "/directory/submit/thanks/")
assert(result.submission_id == "sub_1")
assert(seen.url == "https://stablecoin.hot/api/v1/submit")
assert(seen.headers["Authorization"] == "Bearer sh_dir_test")
assert(seen.body:find('"name":"Acme"', 1, true))
assert(seen.timeout == 15)

-- rate limit
local limited = assert(sdk.new("sh_dir_test", { transport = stub(429, '{"error":"rate_limited"}') }))
local _, limited_err = limited:submit({ name = "Acme" })
assert(limited_err and limited_err.status == 429 and limited_err.code == "rate_limited")

-- validation issues
local invalid = assert(sdk.new("t", {
  transport = stub(400, '{"error":"invalid_payload","issues":[{"path":["website"],"message":"bad"}]}'),
}))
local _, invalid_err = invalid:submit({ name = "Acme" })
assert(invalid_err.code == "invalid_payload" and #invalid_err.issues == 1)

-- malformed responses
local _, html_err = assert(sdk.new("t", { transport = stub(200, "<html>") })):submit({ name = "A" })
assert(html_err.code == "invalid_response" and html_err.status == 200)
local _, empty_err = assert(sdk.new("t", { transport = stub(502, "") })):submit({ name = "A" })
assert(empty_err.code == "http_502")

-- option validation
local missing, missing_err = sdk.new("  ")
assert(missing == nil and missing_err.code == "missing_token")
assert(select(2, sdk.new("t", { timeout = 0 })).code == "invalid_argument")
assert(select(2, sdk.new("t", { timeout = math.huge })).code == "invalid_argument")
assert(select(2, sdk.new("t", { base_url = "ftp://x" })).code == "invalid_argument")
assert(select(2, client:submit("nope")).code == "invalid_payload")

-- hostname matching used for TLS verification
assert(sdk._hostname_matches("stablecoin.hot", "STABLECOIN.hot"))
assert(sdk._hostname_matches("*.example.com", "api.example.com"))
assert(not sdk._hostname_matches("*.example.com", "a.b.example.com"))
assert(not sdk._hostname_matches("*.example.com", "example.com"))
assert(not sdk._hostname_matches("example.com", "evil-example.com"))

-- real LuaSocket transport: connection refused maps to network_error
local offline = assert(sdk.new("t", { base_url = "http://127.0.0.1:1", timeout = 2 }))
local _, net_err = offline:submit({ name = "A" })
assert(net_err.status == 0 and net_err.code == "network_error", net_err.code)

print("lua sdk tests passed")
