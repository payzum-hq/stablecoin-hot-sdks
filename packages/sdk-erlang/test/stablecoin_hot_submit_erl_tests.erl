-module(stablecoin_hot_submit_erl_tests).
-include_lib("eunit/include/eunit.hrl").

-define(M, stablecoin_hot_submit_erl).

payload() ->
    #{<<"name">> => <<"Acme">>, <<"tagline">> => <<"Pay bills with USDC.">>,
      <<"website">> => <<"https://acme.test">>, <<"categories">> => [<<"payments">>],
      <<"contact_email">> => <<"a@acme.test">>}.

new_client_validation_test_() ->
    [?_assertMatch({error, #{code := <<"missing_token">>, status := 0}}, ?M:new_client(<<"  ">>)),
     ?_assertMatch({error, #{code := <<"missing_token">>}}, ?M:new_client(undefined, #{})),
     ?_assertMatch({error, #{code := <<"invalid_argument">>}},
                   ?M:new_client(<<"t">>, #{base_url => <<"ftp://x">>})),
     ?_assertMatch({error, #{code := <<"invalid_argument">>}},
                   ?M:new_client(<<"t">>, #{timeout => 0})),
     ?_assertMatch({ok, #{token := <<"sh_dir_test">>, base_url := <<"https://x.test">>}},
                   ?M:new_client(<<" sh_dir_test ">>, #{base_url => <<"https://x.test//">>}))].

submit_rejects_non_map_payload_test() ->
    {ok, C} = ?M:new_client(<<"t">>),
    ?assertMatch({error, #{code := <<"invalid_payload">>}}, ?M:submit(C, [])).

%% Serves exactly one HTTP response on a local port and sends the raw request to the caller.
serve_once(Status, Body) ->
    {ok, Listen} = gen_tcp:listen(0, [binary, {active, false}, {reuseaddr, true},
                                      {ip, {127, 0, 0, 1}}]),
    {ok, Port} = inet:port(Listen),
    Parent = self(),
    spawn_link(fun() ->
        {ok, Sock} = gen_tcp:accept(Listen),
        Request = read_request(Sock, <<>>),
        Response = [<<"HTTP/1.1 ">>, integer_to_binary(Status), <<" X\r\n">>,
                    <<"content-type: application/json\r\ncontent-length: ">>,
                    integer_to_binary(byte_size(Body)), <<"\r\nconnection: close\r\n\r\n">>, Body],
        ok = gen_tcp:send(Sock, Response),
        ok = gen_tcp:close(Sock),
        ok = gen_tcp:close(Listen),
        Parent ! {request, Request}
    end),
    Port.

read_request(Sock, Acc) ->
    case binary:split(Acc, <<"\r\n\r\n">>) of
        [Head, Rest] ->
            Len = case re:run(Head, <<"(?i)content-length: *(\\d+)">>,
                              [{capture, all_but_first, binary}]) of
                      {match, [L]} -> binary_to_integer(L);
                      nomatch -> 0
                  end,
            Need = Len - byte_size(Rest),
            Extra = case Need > 0 of
                        true -> {ok, More} = gen_tcp:recv(Sock, Need, 5000), More;
                        false -> <<>>
                    end,
            <<Acc/binary, Extra/binary>>;
        [_] ->
            {ok, Data} = gen_tcp:recv(Sock, 0, 5000),
            read_request(Sock, <<Acc/binary, Data/binary>>)
    end.

local_client(Port) ->
    Base = <<"http://127.0.0.1:", (integer_to_binary(Port))/binary>>,
    {ok, C} = ?M:new_client(<<"sh_dir_test">>, #{base_url => Base}),
    C.

submit_success_test() ->
    Port = serve_once(200, <<"{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}">>),
    ?assertEqual({ok, #{redirect => <<"/directory/submit/thanks/">>, submission_id => <<"sub_1">>}},
                 ?M:submit(local_client(Port), payload())),
    receive
        {request, Req} ->
            ?assertMatch({match, _}, re:run(Req, <<"^POST /api/v1/submit ">>)),
            ?assertMatch({match, _}, re:run(Req, <<"(?i)authorization: Bearer sh_dir_test\r\n">>)),
            ?assertMatch({match, _}, re:run(Req, <<"\"name\":\"Acme\"">>))
    after 5000 ->
        ?assert(false)
    end.

submit_maps_rate_limit_test() ->
    Port = serve_once(429, <<"{\"error\":\"rate_limited\"}">>),
    ?assertMatch({error, #{status := 429, code := <<"rate_limited">>}},
                 ?M:submit(local_client(Port), payload())).

submit_maps_invalid_payload_issues_test() ->
    Port = serve_once(400, <<"{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}">>),
    ?assertMatch({error, #{status := 400, code := <<"invalid_payload">>, issues := [_]}},
                 ?M:submit(local_client(Port), payload())).

submit_maps_non_json_error_test() ->
    Port = serve_once(502, <<"<html>">>),
    ?assertMatch({error, #{status := 502, code := <<"http_502">>}},
                 ?M:submit(local_client(Port), payload())).

submit_maps_invalid_success_body_test() ->
    Port = serve_once(200, <<"{\"redirect\":\"\"}">>),
    ?assertMatch({error, #{status := 200, code := <<"invalid_response">>}},
                 ?M:submit(local_client(Port), payload())).

submit_maps_connection_refused_test() ->
    {ok, L} = gen_tcp:listen(0, [{ip, {127, 0, 0, 1}}]),
    {ok, Port} = inet:port(L),
    ok = gen_tcp:close(L),
    ?assertMatch({error, #{status := 0, code := <<"network_error">>}},
                 ?M:submit(local_client(Port), payload())).

%% A listener that accepts but never answers must surface as a timeout.
submit_maps_timeout_test() ->
    {ok, Listen} = gen_tcp:listen(0, [binary, {active, false}, {ip, {127, 0, 0, 1}}]),
    {ok, Port} = inet:port(Listen),
    Base = <<"http://127.0.0.1:", (integer_to_binary(Port))/binary>>,
    {ok, C} = ?M:new_client(<<"t">>, #{base_url => Base, timeout => 300}),
    Result = ?M:submit(C, payload()),
    ok = gen_tcp:close(Listen),
    ?assertMatch({error, #{status := 0, code := <<"timeout">>}}, Result).

%% End-to-end TLS check against the real API: an invalid token must map to 401.
submit_live_invalid_token_test() ->
    {ok, C} = ?M:new_client(<<"sh_dir_invalid">>),
    ?assertMatch({error, #{status := 401, code := <<"invalid_token">>}}, ?M:submit(C, payload())).
