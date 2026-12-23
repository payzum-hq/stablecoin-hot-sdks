import gleam/json
import gleam/list
import gleeunit
import stablecoin_hot_submit_gleam as sdk

pub fn main() -> Nil {
  gleeunit.main()
}

fn acme() -> json.Json {
  json.object([
    #("name", json.string("Acme")),
    #("tagline", json.string("Pay bills with USDC.")),
    #("website", json.string("https://acme.test")),
    #("categories", json.array(["payments"], of: json.string)),
    #("contact_email", json.string("a@acme.test")),
  ])
}

fn error_code(result: Result(a, sdk.SubmitError)) -> #(Int, String) {
  case result {
    Error(e) -> #(e.status, e.code)
    Ok(_) -> #(-1, "ok")
  }
}

pub fn new_client_validation_test() {
  assert error_code(sdk.new_client("   ")) == #(0, "missing_token")
  assert error_code(sdk.new_client_with_options("t", "ftp://x", 1000))
    == #(0, "invalid_argument")
  assert error_code(sdk.new_client_with_options("t", "", 1000))
    == #(0, "invalid_argument")
  assert error_code(sdk.new_client_with_options("t", sdk.default_base_url, 0))
    == #(0, "invalid_argument")
  let assert Ok(_) =
    sdk.new_client_with_options(" t ", "https://example.test//", 1000)
}

pub fn parse_success_test() {
  let assert Ok(result) =
    sdk.parse_response(
      201,
      "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}",
    )
  assert result.redirect == "/directory/submit/thanks/"
  assert result.submission_id == "sub_1"
  let assert Ok(no_id) = sdk.parse_response(200, "{\"redirect\":\"/x\"}")
  assert no_id.submission_id == ""
}

pub fn parse_error_mapping_test() {
  assert error_code(sdk.parse_response(429, "{\"error\":\"rate_limited\"}"))
    == #(429, "rate_limited")
  assert error_code(sdk.parse_response(502, "<html>")) == #(502, "http_502")
  assert error_code(sdk.parse_response(200, "")) == #(200, "invalid_response")
  assert error_code(sdk.parse_response(200, "{\"redirect\":\"\"}"))
    == #(200, "invalid_response")
  let assert Error(invalid) =
    sdk.parse_response(
      400,
      "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}",
    )
  assert invalid.code == "invalid_payload"
  assert list.length(invalid.issues) == 1
}

pub fn submit_connection_refused_maps_network_error_test() {
  let assert Ok(client) =
    sdk.new_client_with_options("t", "http://127.0.0.1:1", 2000)
  assert error_code(sdk.submit(client, acme())) == #(0, "network_error")
}

/// 10.255.255.1 is non-routable, so the request can only end by timing out.
pub fn submit_timeout_maps_timeout_test() {
  let assert Ok(client) =
    sdk.new_client_with_options("t", "http://10.255.255.1", 300)
  assert error_code(sdk.submit(client, acme())) == #(0, "timeout")
}

/// End-to-end TLS check against the real API: an invalid token maps to 401.
pub fn submit_live_invalid_token_test() {
  let assert Ok(client) = sdk.new_client("sh_dir_invalid")
  assert error_code(sdk.submit(client, acme())) == #(401, "invalid_token")
}
