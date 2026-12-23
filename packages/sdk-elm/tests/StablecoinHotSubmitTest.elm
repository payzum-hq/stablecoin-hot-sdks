module StablecoinHotSubmitTest exposing (suite)

import Dict
import Expect
import Http
import StablecoinHotSubmit exposing (BaseUrl(..), decodeResponse, submitUrl)
import Test exposing (Test, describe, test)


meta : Int -> Http.Metadata
meta status =
    { url = "https://stablecoin.hot/api/v1/submit", statusCode = status, statusText = "", headers = Dict.empty }


codeOf : Result StablecoinHotSubmit.Error a -> ( Int, String )
codeOf result =
    case result of
        Err e ->
            ( e.status, e.code )

        Ok _ ->
            ( -1, "ok" )


suite : Test
suite =
    describe "StablecoinHotSubmit"
        [ test "defaultBaseUrl points to stablecoin.hot" <|
            \_ -> Expect.equal (Just "https://stablecoin.hot/api/v1/submit") (submitUrl StablecoinHotSubmit.defaultBaseUrl)
        , test "submitUrl strips trailing slashes" <|
            \_ -> Expect.equal (Just "https://x.test/api/v1/submit") (submitUrl (BaseUrl " https://x.test// "))
        , test "submitUrl rejects non-http hosts" <|
            \_ -> Expect.equal Nothing (submitUrl (BaseUrl "ftp://x"))
        , test "decodes a successful submission" <|
            \_ ->
                decodeResponse (Http.GoodStatus_ (meta 200) "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}")
                    |> Expect.equal (Ok { redirect = "/directory/submit/thanks/", submissionId = "sub_1" })
        , test "missing submission_id defaults to empty" <|
            \_ ->
                decodeResponse (Http.GoodStatus_ (meta 201) "{\"redirect\":\"/x\"}")
                    |> Expect.equal (Ok { redirect = "/x", submissionId = "" })
        , test "maps rate limits" <|
            \_ -> codeOf (decodeResponse (Http.BadStatus_ (meta 429) "{\"error\":\"rate_limited\"}")) |> Expect.equal ( 429, "rate_limited" )
        , test "maps non-JSON errors to http_<status>" <|
            \_ -> codeOf (decodeResponse (Http.BadStatus_ (meta 502) "<html>")) |> Expect.equal ( 502, "http_502" )
        , test "keeps validation issues" <|
            \_ ->
                case decodeResponse (Http.BadStatus_ (meta 400) "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}") of
                    Err e ->
                        Expect.equal ( "invalid_payload", 1 ) ( e.code, List.length e.issues )

                    Ok _ ->
                        Expect.fail "expected invalid_payload"
        , test "rejects empty or redirect-less success bodies" <|
            \_ ->
                [ codeOf (decodeResponse (Http.GoodStatus_ (meta 200) ""))
                , codeOf (decodeResponse (Http.GoodStatus_ (meta 200) "{\"redirect\":\"\"}"))
                ]
                    |> Expect.equal [ ( 200, "invalid_response" ), ( 200, "invalid_response" ) ]
        , test "maps transport failures" <|
            \_ ->
                [ codeOf (decodeResponse Http.Timeout_), codeOf (decodeResponse Http.NetworkError_) ]
                    |> Expect.equal [ ( 0, "timeout" ), ( 0, "network_error" ) ]
        ]
