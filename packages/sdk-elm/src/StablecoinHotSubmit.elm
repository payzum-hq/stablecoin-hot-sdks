module StablecoinHotSubmit exposing
    ( submit, Config, defaultTimeoutMs
    , SubmitResult, Error
    , BaseUrl(..), defaultBaseUrl
    , submitUrl, decodeResponse
    )

{-| Elm SDK for submitting listings to <https://stablecoin.hot>.

Token creation: <https://stablecoin.hot/developers/>
Source: <https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot>

The request runs in the browser, so TLS and proxies are handled by the browser.
Never embed a private token in a public web page; use this from trusted
environments (admin tools, Electron, server-side Elm runners).


# Submitting

@docs submit, Config, defaultTimeoutMs


# Results

@docs SubmitResult, Error


# Host

@docs BaseUrl, defaultBaseUrl


# Lower-level helpers

@docs submitUrl, decodeResponse

-}

import Http
import Json.Decode as Decode exposing (Decoder)
import Json.Encode as Encode
import Task


{-| API host used by the client.
-}
type BaseUrl
    = BaseUrl String


{-| Default API host, `https://stablecoin.hot`.
-}
defaultBaseUrl : BaseUrl
defaultBaseUrl =
    BaseUrl "https://stablecoin.hot"


{-| Default request timeout (15 seconds).
-}
defaultTimeoutMs : Float
defaultTimeoutMs =
    15000


{-| Accepted submission. `submissionId` is empty when the API omits it.
-}
type alias SubmitResult =
    { redirect : String
    , submissionId : String
    }


{-| API, network, timeout or argument failure.

  - `status`: HTTP status, `0` for network, timeout and argument errors.
  - `code`: API error code (`invalid_token`, `rate_limited`, `invalid_payload`, ...),
    `http_<status>` when the body has no code, or `missing_token`, `invalid_argument`,
    `timeout`, `network_error`, `invalid_response`.
  - `issues`: validation issues sent with `invalid_payload`.
  - `body`: raw response body or a human-readable message.

-}
type alias Error =
    { status : Int
    , code : String
    , issues : List Decode.Value
    , body : String
    }


{-| Submit configuration. Use `defaultBaseUrl` and `defaultTimeoutMs` unless you
need to override them.
-}
type alias Config msg =
    { token : String
    , baseUrl : BaseUrl
    , timeoutMs : Float
    , payload : Encode.Value
    , onResult : Result Error SubmitResult -> msg
    }


{-| Submit a listing JSON payload with `Authorization: Bearer <token>`.

    import Json.Encode as Encode

    StablecoinHotSubmit.submit
        { token = "sh_dir_..."
        , baseUrl = StablecoinHotSubmit.defaultBaseUrl
        , timeoutMs = StablecoinHotSubmit.defaultTimeoutMs
        , payload =
            Encode.object
                [ ( "name", Encode.string "Acme" )
                , ( "tagline", Encode.string "Pay bills with USDC." )
                , ( "website", Encode.string "https://acme.example" )
                , ( "categories", Encode.list Encode.string [ "payments" ] )
                , ( "contact_email", Encode.string "founder@acme.example" )
                ]
        , onResult = SubmitDone
        }

A blank token, a non-http(s) base URL or a non-positive timeout produce an
`Err` with `status = 0` without sending a request.

-}
submit : Config msg -> Cmd msg
submit config =
    let
        token =
            String.trim config.token
    in
    case validate token config of
        Err error ->
            Task.succeed (Err error) |> Task.perform config.onResult

        Ok url ->
            Http.request
                { method = "POST"
                , headers =
                    [ Http.header "Authorization" ("Bearer " ++ token)
                    , Http.header "Accept" "application/json"
                    ]
                , url = url
                , body = Http.jsonBody config.payload
                , expect = Http.expectStringResponse config.onResult decodeResponse
                , timeout = Just config.timeoutMs
                , tracker = Nothing
                }


validate : String -> Config msg -> Result Error String
validate token config =
    if String.isEmpty token then
        Err (argumentError "missing_token" "A stablecoin.hot API token is required.")

    else if not (config.timeoutMs > 0) then
        Err (argumentError "invalid_argument" "timeoutMs must be positive.")

    else
        case submitUrl config.baseUrl of
            Just url ->
                Ok url

            Nothing ->
                Err (argumentError "invalid_argument" "baseUrl must start with http:// or https://.")


argumentError : String -> String -> Error
argumentError code message =
    { status = 0, code = code, issues = [], body = message }


{-| Full submit endpoint for a base URL, or `Nothing` when the base URL is not
http(s). Trailing slashes are removed.
-}
submitUrl : BaseUrl -> Maybe String
submitUrl (BaseUrl rawBase) =
    let
        base =
            stripTrailingSlashes (String.trim rawBase)
    in
    if String.startsWith "https://" base || String.startsWith "http://" base then
        Just (base ++ "/api/v1/submit")

    else
        Nothing


stripTrailingSlashes : String -> String
stripTrailingSlashes value =
    if String.endsWith "/" value then
        stripTrailingSlashes (String.dropRight 1 value)

    else
        value


{-| Map an `Http.Response` to the SDK result. Exposed for custom transports and tests.
-}
decodeResponse : Http.Response String -> Result Error SubmitResult
decodeResponse response =
    case response of
        Http.GoodStatus_ metadata body ->
            case Decode.decodeString resultDecoder body of
                Ok result ->
                    Ok result

                Err _ ->
                    Err { status = metadata.statusCode, code = "invalid_response", issues = [], body = body }

        Http.BadStatus_ metadata body ->
            Err (apiError metadata.statusCode body)

        Http.BadUrl_ url ->
            Err (argumentError "invalid_argument" ("Invalid URL: " ++ url))

        Http.Timeout_ ->
            Err (argumentError "timeout" "Request timed out.")

        Http.NetworkError_ ->
            Err (argumentError "network_error" "Could not reach stablecoin.hot.")


resultDecoder : Decoder SubmitResult
resultDecoder =
    Decode.map2 SubmitResult
        (Decode.field "redirect" nonEmptyString)
        (Decode.oneOf [ Decode.field "submission_id" Decode.string, Decode.succeed "" ])


nonEmptyString : Decoder String
nonEmptyString =
    Decode.string
        |> Decode.andThen
            (\s ->
                if String.isEmpty s then
                    Decode.fail "empty string"

                else
                    Decode.succeed s
            )


apiError : Int -> String -> Error
apiError status raw =
    let
        code =
            Decode.decodeString (Decode.field "error" nonEmptyString) raw
                |> Result.withDefault ("http_" ++ String.fromInt status)

        issues =
            Decode.decodeString (Decode.field "issues" (Decode.list Decode.value)) raw
                |> Result.withDefault []
    in
    { status = status, code = code, issues = issues, body = raw }
