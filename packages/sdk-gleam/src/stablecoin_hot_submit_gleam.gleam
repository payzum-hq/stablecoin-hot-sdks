//// Gleam SDK for submitting listings to https://stablecoin.hot.
////
//// Homepage: https://stablecoin.hot
//// Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

import gleam/dynamic.{type Dynamic}
import gleam/dynamic/decode
import gleam/http
import gleam/http/request
import gleam/httpc
import gleam/int
import gleam/json
import gleam/result
import gleam/string

pub const default_base_url = "https://stablecoin.hot"

pub const default_timeout_ms = 15_000

pub opaque type SubmitClient {
  SubmitClient(token: String, base_url: String, timeout_ms: Int)
}

pub type SubmitResult {
  SubmitResult(redirect: String, submission_id: String)
}

/// `status` is the HTTP status (0 for network, timeout and argument errors),
/// `code` the API error code, `issues` the validation issues sent with
/// `invalid_payload` (empty when absent) and `body` the raw response body or a
/// human-readable message.
pub type SubmitError {
  SubmitError(status: Int, code: String, issues: List(Dynamic), body: String)
}

pub fn new_client(token: String) -> Result(SubmitClient, SubmitError) {
  new_client_with_options(token, default_base_url, default_timeout_ms)
}

pub fn new_client_with_options(
  token: String,
  base_url: String,
  timeout_ms: Int,
) -> Result(SubmitClient, SubmitError) {
  let token = string.trim(token)
  let base = strip_trailing_slashes(string.trim(base_url))
  let is_http =
    string.starts_with(base, "https://") || string.starts_with(base, "http://")
  case token, is_http, timeout_ms > 0 {
    "", _, _ ->
      Error(argument_error(
        "missing_token",
        "A stablecoin.hot API token is required.",
      ))
    _, False, _ ->
      Error(argument_error(
        "invalid_argument",
        "base_url must start with http:// or https://.",
      ))
    _, _, False ->
      Error(argument_error(
        "invalid_argument",
        "timeout_ms must be a positive integer.",
      ))
    _, True, True ->
      Ok(SubmitClient(token: token, base_url: base, timeout_ms: timeout_ms))
  }
}

fn argument_error(code: String, message: String) -> SubmitError {
  SubmitError(status: 0, code: code, issues: [], body: message)
}

fn strip_trailing_slashes(value: String) -> String {
  case string.ends_with(value, "/") {
    True -> strip_trailing_slashes(string.drop_end(value, 1))
    False -> value
  }
}

/// POST the payload to `<base_url>/api/v1/submit` with a Bearer token.
/// TLS certificates are verified and redirects are not followed.
pub fn submit(
  client: SubmitClient,
  payload: json.Json,
) -> Result(SubmitResult, SubmitError) {
  use base_request <- result.try(
    request.to(client.base_url <> "/api/v1/submit")
    |> result.replace_error(argument_error(
      "invalid_argument",
      "Could not build the submit URL.",
    )),
  )
  let req =
    base_request
    |> request.set_method(http.Post)
    |> request.set_header("authorization", "Bearer " <> client.token)
    |> request.set_header("content-type", "application/json")
    |> request.set_header("accept", "application/json")
    |> request.set_header("user-agent", "stablecoin-hot-submit-gleam/0.1.0")
    |> request.set_body(json.to_string(payload))
  let config =
    httpc.configure()
    |> httpc.verify_tls(True)
    |> httpc.follow_redirects(False)
    |> httpc.timeout(client.timeout_ms)
  case httpc.dispatch(config, req) {
    Ok(response) -> parse_response(response.status, response.body)
    Error(error) -> Error(transport_error(error))
  }
}

fn transport_error(error: httpc.HttpError) -> SubmitError {
  case error {
    httpc.ResponseTimeout -> argument_error("timeout", "Request timed out.")
    httpc.InvalidUtf8Response ->
      argument_error("invalid_response", "Response body is not valid UTF-8.")
    httpc.FailedToConnect(..) ->
      argument_error(
        "network_error",
        "Could not reach stablecoin.hot: " <> string.inspect(error),
      )
  }
}

/// Map an HTTP status and raw body to a result. Public so callers with their
/// own HTTP stack can reuse the response contract.
pub fn parse_response(
  status: Int,
  raw: String,
) -> Result(SubmitResult, SubmitError) {
  case status >= 200 && status < 300 {
    True -> decode_result(status, raw)
    False -> Error(decode_error(status, raw))
  }
}

fn decode_result(
  status: Int,
  raw: String,
) -> Result(SubmitResult, SubmitError) {
  let decoder = {
    use redirect <- decode.field("redirect", decode.string)
    use submission_id <- decode.optional_field(
      "submission_id",
      "",
      decode.string,
    )
    decode.success(SubmitResult(redirect:, submission_id:))
  }
  case json.parse(raw, using: decoder) {
    Ok(SubmitResult(redirect: "", ..)) | Error(_) ->
      Error(SubmitError(
        status:,
        code: "invalid_response",
        issues: [],
        body: raw,
      ))
    Ok(parsed) -> Ok(parsed)
  }
}

fn decode_error(status: Int, raw: String) -> SubmitError {
  let decoder = {
    use code <- decode.optional_field("error", "", decode.string)
    use issues <- decode.optional_field(
      "issues",
      [],
      decode.list(decode.dynamic),
    )
    decode.success(#(code, issues))
  }
  let #(code, issues) =
    json.parse(raw, using: decoder) |> result.unwrap(#("", []))
  let code = case code {
    "" -> "http_" <> int.to_string(status)
    _ -> code
  }
  SubmitError(status:, code:, issues:, body: raw)
}
