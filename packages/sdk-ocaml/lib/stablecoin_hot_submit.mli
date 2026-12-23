(** OCaml SDK for submitting listings to {{:https://stablecoin.hot} stablecoin.hot}.

    Create an API token at {{:https://stablecoin.hot/developers/} stablecoin.hot/developers}.
    Source: {{:https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot} GitLab}. *)

type client = private {
  token : string;
  base_url : string;
  timeout : float;  (** Seconds. *)
}

type submit_result = {
  redirect : string;
  submission_id : string;
}

(** [status] is the HTTP status (0 for network/timeout/argument failures), [code] the API
    error code ([invalid_token], [rate_limited], [invalid_payload], ...), [issues] the
    validation issues sent with [invalid_payload] and [body] the raw response body or a
    human-readable message. *)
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

(** Pluggable HTTP transport, mainly for tests. *)
type transport = url:string -> headers:(string * string) list -> body:string -> response Lwt.t

val default_base_url : string

val create :
  token:string -> ?base_url:string -> ?timeout:float -> unit -> (client, error) result
(** Validates the token (non-blank), the base URL (http/https) and the timeout (> 0). *)

val default_transport : transport

val submit :
  ?transport:transport -> client -> Yojson.Safe.t -> (submit_result, error) result Lwt.t
(** POSTs [payload] to [base_url ^ "/api/v1/submit"] with [Authorization: Bearer <token>].
    Never raises: every failure is returned as [Error]. *)
