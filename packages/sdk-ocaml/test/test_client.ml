(* Tests for Stablecoin_hot_submit using a stub transport (no network). *)
module S = Stablecoin_hot_submit

let payload =
  Yojson.Safe.from_string
    {|{"name":"Acme","tagline":"Pay bills with USDC.","website":"https://acme.test","categories":["payments"],"contact_email":"a@acme.test"}|}

let client () =
  match S.create ~token:"  sh_dir_test  " ~base_url:"https://example.test//" () with
  | Ok c -> c
  | Error e -> failwith ("unexpected: " ^ e.body)

let stub ?(seen = ref []) status raw : S.transport =
 fun ~url ~headers ~body ->
  seen := [ ("url", url); ("body", body) ] @ headers;
  Lwt.return { S.http_status = status; raw_body = raw }

let run ?seen status raw = Lwt_main.run (S.submit ~transport:(stub ?seen status raw) (client ()) payload)

let expect_error code status = function
  | Ok _ -> failwith ("expected error " ^ code)
  | Error (e : S.error) ->
      if e.code <> code || e.status <> status then
        failwith (Printf.sprintf "expected %s/%d, got %s/%d" code status e.code e.status)

let test_validation () =
  let is_error code = function Error (e : S.error) -> e.code = code | Ok _ -> false in
  assert (is_error "missing_token" (S.create ~token:"   " ()));
  assert (is_error "invalid_argument" (S.create ~token:"t" ~base_url:"ftp://x" ()));
  assert (is_error "invalid_argument" (S.create ~token:"t" ~timeout:0.0 ()));
  assert (is_error "invalid_argument" (S.create ~token:"t" ~timeout:Float.nan ()))

let test_success () =
  let seen = ref [] in
  match run ~seen 200 {|{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}|} with
  | Error e -> failwith ("unexpected error: " ^ e.code)
  | Ok r ->
      assert (r.redirect = "/directory/submit/thanks/");
      assert (r.submission_id = "sub_1");
      assert (List.assoc "url" !seen = "https://example.test/api/v1/submit");
      assert (List.assoc "Authorization" !seen = "Bearer sh_dir_test");
      assert (List.assoc "Content-Type" !seen = "application/json");
      let sent = Yojson.Safe.from_string (List.assoc "body" !seen) in
      assert (Yojson.Safe.equal sent payload)

let test_errors () =
  expect_error "rate_limited" 429 (run 429 {|{"error":"rate_limited"}|});
  expect_error "invalid_token" 401 (run 401 {|{"error":"invalid_token"}|});
  expect_error "http_502" 502 (run 502 "<html>");
  expect_error "invalid_response" 200 (run 200 "");
  expect_error "invalid_response" 200 (run 200 {|{"redirect":""}|});
  match run 400 {|{"error":"invalid_payload","issues":[{"path":"name"}]}|} with
  | Error e -> assert (e.code = "invalid_payload" && List.length e.issues = 1)
  | Ok _ -> failwith "expected invalid_payload"

let test_transport_failures () =
  let failing : S.transport = fun ~url:_ ~headers:_ ~body:_ -> Lwt.fail (Failure "boom") in
  expect_error "network_error" 0 (Lwt_main.run (S.submit ~transport:failing (client ()) payload));
  let slow : S.transport =
   fun ~url:_ ~headers:_ ~body:_ ->
    Lwt.bind (Lwt_unix.sleep 5.0) (fun () -> Lwt.return { S.http_status = 200; raw_body = "" })
  and quick =
    match S.create ~token:"t" ~timeout:0.05 () with Ok c -> c | Error e -> failwith e.body
  in
  expect_error "timeout" 0 (Lwt_main.run (S.submit ~transport:slow quick payload))

let () =
  test_validation ();
  test_success ();
  test_errors ();
  test_transport_failures ();
  print_endline "ocaml sdk tests passed"
