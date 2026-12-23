(* Manual end-to-end check against the real API over TLS:
   dune exec test/live_check.exe
   An invalid token must come back as 401 invalid_token. *)
let () =
  match Stablecoin_hot_submit.create ~token:"sh_dir_invalid" () with
  | Error e -> failwith e.body
  | Ok client -> (
      match Lwt_main.run (Stablecoin_hot_submit.submit client (`Assoc [])) with
      | Ok _ -> failwith "expected 401 invalid_token"
      | Error e ->
          Printf.printf "live status: %d code: %s\n" e.status e.code;
          if e.status <> 401 || e.code <> "invalid_token" then exit 1)
