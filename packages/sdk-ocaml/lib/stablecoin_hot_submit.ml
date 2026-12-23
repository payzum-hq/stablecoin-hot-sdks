(* OCaml SDK for submitting listings to https://stablecoin.hot.
   Homepage: https://stablecoin.hot
   Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot *)

open Lwt.Infix

type client = {
  token : string;
  base_url : string;
  timeout : float;
}

type submit_result = {
  redirect : string;
  submission_id : string;
}

type error = {
  status : int;
  code : string;
  issues : Yojson.Safe.t list;
  body : string;
}

type response = {
  http_status : int;
  raw_body : string;
}

type transport = url:string -> headers:(string * string) list -> body:string -> response Lwt.t

let default_base_url = "https://stablecoin.hot"
let user_agent = "stablecoin-hot-submit-ocaml/0.1.0"

let fail ?(status = 0) ?(issues = []) ?(body = "") code = Error { status; code; issues; body }

let rec strip_trailing_slashes s =
  let len = String.length s in
  if len > 0 && s.[len - 1] = '/' then strip_trailing_slashes (String.sub s 0 (len - 1)) else s

let starts_with ~prefix s =
  let n = String.length prefix in
  String.length s >= n && String.sub s 0 n = prefix

let create ~token ?(base_url = default_base_url) ?(timeout = 15.0) () =
  let token = String.trim token in
  let base_url = strip_trailing_slashes (String.trim base_url) in
  if token = "" then fail ~body:"A stablecoin.hot API token is required." "missing_token"
  else if Float.is_nan timeout || timeout <= 0.0 then
    fail ~body:"timeout must be a positive number of seconds." "invalid_argument"
  else if not (starts_with ~prefix:"https://" base_url || starts_with ~prefix:"http://" base_url)
  then fail ~body:"base_url must start with http:// or https://." "invalid_argument"
  else Ok { token; base_url; timeout }

(* The default transport uses cohttp-lwt-unix; HTTPS goes through tls-lwt,
   which verifies certificates against the system trust store (ca-certs). *)
let default_transport ~url ~headers ~body =
  let headers = Cohttp.Header.of_list headers in
  Cohttp_lwt_unix.Client.post ~headers ~body:(Cohttp_lwt.Body.of_string body) (Uri.of_string url)
  >>= fun (response, response_body) ->
  Cohttp_lwt.Body.to_string response_body >|= fun raw_body ->
  { http_status = Cohttp.Code.code_of_status (Cohttp.Response.status response); raw_body }

let string_field name = function
  | `Assoc fields -> (
      match List.assoc_opt name fields with Some (`String s) when s <> "" -> Some s | _ -> None)
  | _ -> None

let issues_of = function
  | `Assoc fields -> ( match List.assoc_opt "issues" fields with Some (`List l) -> l | _ -> [])
  | _ -> []

let parse_response { http_status = status; raw_body = raw } =
  let decoded = try Yojson.Safe.from_string raw with Yojson.Json_error _ -> `Null in
  if status < 200 || status >= 300 then
    let code =
      match string_field "error" decoded with
      | Some c -> c
      | None -> "http_" ^ string_of_int status
    in
    fail ~status ~issues:(issues_of decoded) ~body:raw code
  else
    match string_field "redirect" decoded with
    | Some redirect ->
        let submission_id = Option.value ~default:"" (string_field "submission_id" decoded) in
        Ok { redirect; submission_id }
    | None -> fail ~status ~body:raw "invalid_response"

let submit ?(transport = default_transport) client payload =
  let url = client.base_url ^ "/api/v1/submit" in
  let headers =
    [
      ("Authorization", "Bearer " ^ client.token);
      ("Content-Type", "application/json");
      ("Accept", "application/json");
      ("User-Agent", user_agent);
    ]
  in
  let body = Yojson.Safe.to_string payload in
  Lwt.catch
    (fun () ->
      Lwt_unix.with_timeout client.timeout (fun () -> transport ~url ~headers ~body)
      >|= parse_response)
    (function
      | Lwt_unix.Timeout -> Lwt.return (fail ~body:"Request timed out." "timeout")
      | exn ->
          Lwt.return
            (fail ~body:("Could not reach stablecoin.hot: " ^ Printexc.to_string exn) "network_error"))
