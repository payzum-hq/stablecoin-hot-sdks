-- | PureScript SDK for submitting listings to <https://stablecoin.hot>.
-- |
-- | Homepage: https://stablecoin.hot
-- | Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
-- |
-- | Uses the global `fetch` (Node.js 18+ or a browser); TLS is verified by the runtime.
module StablecoinHotSubmit
  ( SubmitClient
  , SubmitResult
  , SubmitError
  , defaultBaseUrl
  , defaultTimeoutMs
  , newClient
  , newClientWith
  , submit
  , parseResponse
  ) where

import Prelude

import Control.Promise (Promise, toAffE)
import Data.Argonaut.Core (Json, stringify, toArray, toObject, toString)
import Data.Argonaut.Parser (jsonParser)
import Data.Either (Either(..), hush)
import Data.Maybe (Maybe(..), fromMaybe)
import Data.String (Pattern(..), stripPrefix, stripSuffix, trim)
import Effect (Effect)
import Effect.Aff (Aff)
import Foreign.Object (Object)
import Foreign.Object as Obj

type RawResponse = { status :: Int, body :: String, failure :: String }

foreign import postJsonImpl :: String -> String -> String -> Int -> Effect (Promise RawResponse)

newtype SubmitClient = SubmitClient
  { token :: String
  , baseUrl :: String
  , timeoutMs :: Int
  }

type SubmitResult =
  { redirect :: String
  , submissionId :: String
  }

-- | `status` is the HTTP status (0 for network, timeout and argument errors),
-- | `code` the API error code, `issues` the validation issues sent with
-- | `invalid_payload` and `body` the raw response body or a message.
type SubmitError =
  { status :: Int
  , code :: String
  , issues :: Array Json
  , body :: String
  }

defaultBaseUrl :: String
defaultBaseUrl = "https://stablecoin.hot"

defaultTimeoutMs :: Int
defaultTimeoutMs = 15000

newClient :: String -> Either SubmitError SubmitClient
newClient token = newClientWith token defaultBaseUrl defaultTimeoutMs

newClientWith :: String -> String -> Int -> Either SubmitError SubmitClient
newClientWith rawToken rawBase timeoutMs =
  let
    token = trim rawToken
    baseUrl = stripTrailingSlashes (trim rawBase)
  in
    if token == "" then Left (argumentError "missing_token" "A stablecoin.hot API token is required.")
    else if not (startsWith "https://" baseUrl || startsWith "http://" baseUrl) then
      Left (argumentError "invalid_argument" "baseUrl must start with http:// or https://.")
    else if timeoutMs <= 0 then Left (argumentError "invalid_argument" "timeoutMs must be positive.")
    else Right (SubmitClient { token, baseUrl, timeoutMs })

argumentError :: String -> String -> SubmitError
argumentError code body = { status: 0, code, issues: [], body }

startsWith :: String -> String -> Boolean
startsWith prefix value = stripPrefix (Pattern prefix) value /= Nothing

stripTrailingSlashes :: String -> String
stripTrailingSlashes value = case stripSuffix (Pattern "/") value of
  Just trimmed -> stripTrailingSlashes trimmed
  Nothing -> value

-- | POST the payload with `Authorization: Bearer <token>`. Never throws:
-- | transport failures are returned as `Left` with `status = 0`.
submit :: SubmitClient -> Json -> Aff (Either SubmitError SubmitResult)
submit (SubmitClient client) payload = do
  raw <- toAffE (postJsonImpl (client.baseUrl <> "/api/v1/submit") client.token (stringify payload) client.timeoutMs)
  pure case raw.failure of
    "" -> parseResponse raw.status raw.body
    "timeout" -> Left (argumentError "timeout" "Request timed out.")
    failure -> Left (argumentError failure ("Could not reach stablecoin.hot: " <> raw.body))

-- | Map an HTTP status and raw body to the SDK result.
parseResponse :: Int -> String -> Either SubmitError SubmitResult
parseResponse status body =
  let
    decoded :: Maybe (Object Json)
    decoded = hush (jsonParser body) >>= toObject
  in
    if status >= 200 && status < 300 then
      case decoded >>= nonEmptyField "redirect" of
        Just redirect ->
          Right { redirect, submissionId: fromMaybe "" (decoded >>= Obj.lookup "submission_id" >>= toString) }
        Nothing -> Left { status, code: "invalid_response", issues: [], body }
    else
      Left
        { status
        , code: fromMaybe ("http_" <> show status) (decoded >>= nonEmptyField "error")
        , issues: fromMaybe [] (decoded >>= Obj.lookup "issues" >>= toArray)
        , body
        }

nonEmptyField :: String -> Object Json -> Maybe String
nonEmptyField key obj = case Obj.lookup key obj >>= toString of
  Just "" -> Nothing
  other -> other
