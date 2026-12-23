import std/[json, net, strutils, unittest]
import stablecoin_hot_submit

proc stub(status: int; content: string): Transport =
  result = proc(url, authorization, body: string, timeoutMs: int): tuple[status: int, content: string] =
    (status, content)

proc errorOf(client: SubmitClient; payload: JsonNode): ref StablecoinHotError =
  try:
    discard client.submit(payload)
  except StablecoinHotError as e:
    result = e

proc clientError(token: string; baseUrl = DefaultBaseUrl; timeoutMs = 15000): ref StablecoinHotError =
  try:
    discard newClient(token, baseUrl = baseUrl, timeoutMs = timeoutMs)
  except StablecoinHotError as e:
    result = e

let acme = %*{
  "name": "Acme",
  "tagline": "Pay bills with USDC.",
  "website": "https://acme.test",
  "categories": ["payments"],
  "contact_email": "a@acme.test",
}

suite "stablecoin_hot_submit":
  test "submits with bearer token":
    var seenAuth, seenUrl, seenBody = ""
    let transport: Transport = proc(url, authorization, body: string, timeoutMs: int): tuple[status: int, content: string] =
      seenUrl = url
      seenAuth = authorization
      seenBody = body
      (200, """{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}""")
    let result = newClient("sh_dir_test", transport = transport).submit(acme)
    check result.redirect == "/directory/submit/thanks/"
    check result.submissionId == "sub_1"
    check seenUrl == "https://stablecoin.hot/api/v1/submit"
    check seenAuth == "Bearer sh_dir_test"
    check "\"name\":\"Acme\"" in seenBody

  test "maps API errors":
    let limited = newClient("t", transport = stub(429, """{"error":"rate_limited"}""")).errorOf(acme)
    check limited != nil
    check limited.status == 429
    check limited.code == "rate_limited"

    let invalid = newClient("t", transport = stub(400,
      """{"error":"invalid_payload","issues":[{"path":"name"}]}""")).errorOf(acme)
    check invalid.code == "invalid_payload"
    check invalid.issues.len == 1

    check newClient("t", transport = stub(502, "<html>")).errorOf(acme).code == "http_502"
    check newClient("t", transport = stub(200, "")).errorOf(acme).code == "invalid_response"
    check newClient("t", transport = stub(200, """{"redirect":""}""")).errorOf(acme).code == "invalid_response"

  test "default transport maps connection failures":
    let socket = newSocket()
    socket.bindAddr(Port(0), "127.0.0.1")
    let port = socket.getLocalAddr()[1]
    socket.close()
    let refused = newClient("t", baseUrl = "http://127.0.0.1:" & $port).errorOf(acme)
    check refused != nil
    check refused.code == "network_error"
    check refused.status == 0

  test "default transport times out":
    let listener = newSocket()
    listener.bindAddr(Port(0), "127.0.0.1")
    listener.listen()
    let port = listener.getLocalAddr()[1]
    let slow = newClient("t", baseUrl = "http://127.0.0.1:" & $port, timeoutMs = 300).errorOf(acme)
    listener.close()
    check slow != nil
    check slow.code == "timeout"

  test "validates arguments":
    check clientError("  ").code == "missing_token"
    check clientError("t", timeoutMs = 0).code == "invalid_argument"
    check clientError("t", baseUrl = "ftp://x").code == "invalid_argument"
    check clientError("t", baseUrl = "https://").code == "invalid_argument"
    check newClient("t").errorOf(%*[1, 2]).code == "invalid_payload"
    check newClient("t").errorOf(nil).code == "invalid_payload"
