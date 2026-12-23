## Nim SDK for submitting listings to https://stablecoin.hot with an API token.
## Homepage: https://stablecoin.hot
## Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
##
## The API is HTTPS-only, so the default transport needs OpenSSL: compile with `-d:ssl`.

import std/[httpclient, json, net, strutils]

when not defined(ssl):
  {.error: "stablecoin_hot_submit talks to https://stablecoin.hot; compile with -d:ssl".}

const
  DefaultBaseUrl* = "https://stablecoin.hot"
  UserAgent = "stablecoin-hot-submit-nim/0.1.0"

type
  SubmitResult* = object
    redirect*: string
    submissionId*: string

  StablecoinHotError* = object of CatchableError
    ## `status` is the HTTP status (0 for network/timeout failures), `code` the
    ## API error code, `issues` the validation issues sent with `invalid_payload`
    ## and `body` the raw response body.
    status*: int
    code*: string
    issues*: seq[JsonNode]
    body*: string

  Transport* = proc(url, authorization, body: string, timeoutMs: int): tuple[status: int, content: string]
    ## Injectable HTTP layer (tests, custom proxies). Receives the full
    ## `Authorization` header value.

  SubmitClient* = ref object
    token*: string
    baseUrl*: string
    timeoutMs*: int
    transport*: Transport

proc fail(message: string; status = 0; code = "request_failed"; body = "";
          issues: seq[JsonNode] = @[]): ref StablecoinHotError =
  result = newException(StablecoinHotError, message)
  result.status = status
  result.code = code
  result.issues = issues
  result.body = body

proc newClient*(token: string; baseUrl = DefaultBaseUrl; timeoutMs = 15000;
                transport: Transport = nil): SubmitClient =
  ## Create a client; tokens are created at https://stablecoin.hot/developers/.
  let trimmed = token.strip()
  if trimmed.len == 0:
    raise fail("A stablecoin.hot API token is required.", code = "missing_token")
  if timeoutMs <= 0:
    raise fail("timeoutMs must be positive.", code = "invalid_argument")
  let normalized = baseUrl.strip().strip(leading = false, chars = {'/'})
  let scheme = if normalized.startsWith("https://"): "https://"
               elif normalized.startsWith("http://"): "http://"
               else: ""
  if scheme.len == 0 or normalized.len == scheme.len:
    raise fail("baseUrl must start with http:// or https://.", code = "invalid_argument")
  SubmitClient(token: trimmed, baseUrl: normalized, timeoutMs: timeoutMs, transport: transport)

proc defaultTransport(url, authorization, body: string, timeoutMs: int): tuple[status: int, content: string] =
  let requestHeaders = newHttpHeaders({
    "Authorization": authorization,
    "Content-Type": "application/json",
    "Accept": "application/json",
  })
  # Redirects are not followed: a POST must not be silently replayed as GET.
  var http = newHttpClient(userAgent = UserAgent, maxRedirects = 0,
                           timeout = timeoutMs, headers = requestHeaders)
  defer: http.close()
  try:
    let response = http.request(url, httpMethod = HttpPost, body = body)
    result = (response.code.int, response.body)
  except TimeoutError:
    raise fail("Request timed out.", code = "timeout")
  except CatchableError as e:
    raise fail("Could not reach stablecoin.hot: " & e.msg, code = "network_error")

proc decodeJson(content: string): JsonNode =
  ## Returns nil for empty or non-JSON bodies (proxy HTML pages, truncation).
  if content.len == 0:
    return nil
  try:
    result = parseJson(content)
  except JsonParsingError, ValueError:
    result = nil

proc stringField(decoded: JsonNode; key: string): string =
  if decoded != nil and decoded.kind == JObject and decoded.hasKey(key) and
      decoded[key].kind == JString:
    result = decoded[key].getStr()

proc submit*(client: SubmitClient; payload: JsonNode): SubmitResult =
  ## Send one submission to POST /api/v1/submit. Never retries; raises
  ## `StablecoinHotError` on failure.
  if payload == nil or payload.kind != JObject:
    raise fail("Submission payload must be a JSON object.", code = "invalid_payload")
  let url = client.baseUrl & "/api/v1/submit"
  let transport = if client.transport != nil: client.transport else: defaultTransport
  let sent = transport(url, "Bearer " & client.token, $payload, client.timeoutMs)
  let decoded = decodeJson(sent.content)
  if sent.status < 200 or sent.status >= 300:
    var code = stringField(decoded, "error")
    if code.len == 0:
      code = "http_" & $sent.status
    var issues: seq[JsonNode] = @[]
    if decoded != nil and decoded.kind == JObject and decoded.hasKey("issues") and
        decoded["issues"].kind == JArray:
      issues = decoded["issues"].getElems()
    raise fail("Submission failed: " & code, status = sent.status, code = code,
               body = sent.content, issues = issues)
  let redirect = stringField(decoded, "redirect")
  if redirect.len == 0:
    raise fail("Unexpected response from the submit API.", status = sent.status,
               code = "invalid_response", body = sent.content)
  SubmitResult(redirect: redirect, submissionId: stringField(decoded, "submission_id"))
