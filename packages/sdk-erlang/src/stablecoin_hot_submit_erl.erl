%%% Erlang SDK for submitting listings to https://stablecoin.hot.
%%% Homepage: https://stablecoin.hot
%%% Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
-module(stablecoin_hot_submit_erl).

-export([new_client/1, new_client/2, submit/2]).

-export_type([client/0, submit_result/0, submit_error/0]).

-define(DEFAULT_BASE_URL, <<"https://stablecoin.hot">>).
-define(DEFAULT_TIMEOUT_MS, 15000).
-define(USER_AGENT, "stablecoin-hot-submit-erlang/0.1.0").

-type client() :: #{token := binary(), base_url := binary(), timeout := pos_integer()}.
-type submit_result() :: #{redirect := binary(), submission_id := binary()}.
%% status is the HTTP status (0 for network/timeout/argument failures); issues holds the
%% validation issues sent with invalid_payload; body is the raw response or a message.
-type submit_error() :: #{status := non_neg_integer(), code := binary(), issues := list(),
                          body := binary()}.
-type options() :: #{base_url => iodata(), timeout => pos_integer()}.

-spec new_client(iodata()) -> {ok, client()} | {error, submit_error()}.
new_client(Token) ->
    new_client(Token, #{}).

-spec new_client(iodata(), options()) -> {ok, client()} | {error, submit_error()}.
new_client(Token, Opts) when (is_binary(Token) orelse is_list(Token)), is_map(Opts) ->
    Trimmed = trim(Token),
    BaseUrl = trim_trailing_slashes(trim(maps:get(base_url, Opts, ?DEFAULT_BASE_URL))),
    Timeout = maps:get(timeout, Opts, ?DEFAULT_TIMEOUT_MS),
    if
        Trimmed =:= <<>> ->
            error_result(0, <<"missing_token">>, <<"A stablecoin.hot API token is required.">>);
        not is_integer(Timeout) orelse Timeout =< 0 ->
            error_result(0, <<"invalid_argument">>, <<"timeout must be a positive integer (ms).">>);
        true ->
            case is_http_url(BaseUrl) of
                true -> {ok, #{token => Trimmed, base_url => BaseUrl, timeout => Timeout}};
                false ->
                    error_result(0, <<"invalid_argument">>,
                                 <<"base_url must start with http:// or https://.">>)
            end
    end;
new_client(_, _) ->
    error_result(0, <<"missing_token">>, <<"A stablecoin.hot API token is required.">>).

-spec submit(client(), map()) -> {ok, submit_result()} | {error, submit_error()}.
submit(#{token := Token, base_url := BaseUrl, timeout := Timeout}, Payload) when is_map(Payload) ->
    case application:ensure_all_started([inets, ssl]) of
        {ok, _} -> do_submit(Token, BaseUrl, Timeout, Payload);
        {error, Reason} -> error_result(0, <<"network_error">>, format(Reason))
    end;
submit(_, _) ->
    error_result(0, <<"invalid_payload">>, <<"Submission payload must be a map.">>).

do_submit(Token, BaseUrl, Timeout, Payload) ->
    Url = binary_to_list(<<BaseUrl/binary, "/api/v1/submit">>),
    Headers = [{"authorization", binary_to_list(<<"Bearer ", Token/binary>>)},
               {"accept", "application/json"},
               {"user-agent", ?USER_AGENT}],
    Body = iolist_to_binary(json:encode(Payload)),
    HttpOpts = [{timeout, Timeout}, {connect_timeout, Timeout}, {autoredirect, false},
                {ssl, ssl_options()}],
    Request = {Url, Headers, "application/json", Body},
    case httpc:request(post, Request, HttpOpts, [{body_format, binary}]) of
        {ok, {{_Version, Status, _Reason}, _RespHeaders, Raw}} ->
            handle_response(Status, Raw);
        {error, timeout} ->
            error_result(0, <<"timeout">>, <<"Request timed out.">>);
        {error, Reason} ->
            error_result(0, <<"network_error">>,
                         <<"Could not reach stablecoin.hot: ", (format(Reason))/binary>>)
    end.

handle_response(Status, Raw) when Status >= 200, Status < 300 ->
    case decode_json(Raw) of
        #{<<"redirect">> := Redirect} = Decoded when is_binary(Redirect), Redirect =/= <<>> ->
            {ok, #{redirect => Redirect,
                   submission_id => binary_field(<<"submission_id">>, Decoded)}};
        _ ->
            error_result(Status, <<"invalid_response">>, Raw)
    end;
handle_response(Status, Raw) ->
    Decoded = decode_json(Raw),
    Code = case binary_field(<<"error">>, Decoded) of
               <<>> -> <<"http_", (integer_to_binary(Status))/binary>>;
               Err -> Err
           end,
    Issues = case Decoded of
                 #{<<"issues">> := L} when is_list(L) -> L;
                 _ -> []
             end,
    {error, #{status => Status, code => Code, issues => Issues, body => Raw}}.

error_result(Status, Code, Body) ->
    {error, #{status => Status, code => Code, issues => [], body => Body}}.

binary_field(Key, #{} = Map) ->
    case maps:get(Key, Map, <<>>) of
        V when is_binary(V) -> V;
        _ -> <<>>
    end;
binary_field(_, _) ->
    <<>>.

decode_json(Raw) ->
    try json:decode(Raw)
    catch error:_ -> undefined
    end.

trim(Value) ->
    case unicode:characters_to_binary(Value) of
        Bin when is_binary(Bin) -> string:trim(Bin);
        _ -> <<>>
    end.

trim_trailing_slashes(Bin) ->
    string:trim(Bin, trailing, "/").

is_http_url(<<"https://", _/binary>>) -> true;
is_http_url(<<"http://", _/binary>>) -> true;
is_http_url(_) -> false.

format(Term) ->
    unicode:characters_to_binary(io_lib:format("~0p", [Term])).

ssl_options() ->
    [{verify, verify_peer},
     {cacerts, public_key:cacerts_get()},
     {customize_hostname_check,
      [{match_fun, public_key:pkix_verify_hostname_match_fun(https)}]}].
