{-# LANGUAGE OverloadedStrings #-}
-- | Haskell SDK for submitting listings to <https://stablecoin.hot>.
--
-- Token creation: <https://stablecoin.hot/developers/>
-- Source: <https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot>
module StablecoinHotSubmit
  ( SubmitClient
  , clientBaseUrl
  , clientTimeoutMicros
  , defaultBaseUrl
  , defaultTimeoutMicros
  , newClient
  , newClientWith
  , submit
  , parseResponse
  , StablecoinHotError (..)
  , SubmitResult (..)
  ) where

import Control.Exception (Exception, try)
import Data.Aeson (FromJSON (..), Value, eitherDecode, encode, withObject, (.!=), (.:), (.:?))
import qualified Data.ByteString.Lazy as BL
import qualified Data.Text as T
import qualified Data.Text.Encoding as TE
import qualified Data.Text.Encoding.Error as TEE
import qualified Data.Text.Lazy as TL
import qualified Data.Text.Lazy.Encoding as TLE
import Network.HTTP.Client
import Network.HTTP.Types.Header (hAccept, hAuthorization, hContentType, hUserAgent)
import Network.HTTP.Types.Status (statusCode)

-- | @errorStatus@ is the HTTP status (0 for network, timeout and argument
-- errors), @errorCode@ the API error code, @errorIssues@ the validation issues
-- sent with @invalid_payload@ and @errorBody@ the raw body or a message.
data StablecoinHotError = StablecoinHotError
  { errorStatus :: Int
  , errorCode :: String
  , errorIssues :: [Value]
  , errorBody :: String
  }
  deriving (Show, Eq)

instance Exception StablecoinHotError

data SubmitClient = SubmitClient
  { clientToken :: T.Text
  , clientBaseUrl :: T.Text
  , clientTimeoutMicros :: Int
  , clientManager :: Manager
  }

data SubmitResult = SubmitResult
  { redirect :: T.Text
  , submissionId :: T.Text
  }
  deriving (Show, Eq)

instance FromJSON SubmitResult where
  parseJSON = withObject "SubmitResult" $ \o ->
    SubmitResult <$> o .: "redirect" <*> o .:? "submission_id" .!= ""

data ErrorEnvelope = ErrorEnvelope (Maybe T.Text) [Value]

instance FromJSON ErrorEnvelope where
  parseJSON = withObject "ErrorEnvelope" $ \o ->
    ErrorEnvelope <$> o .:? "error" <*> o .:? "issues" .!= []

defaultBaseUrl :: T.Text
defaultBaseUrl = "https://stablecoin.hot"

-- | 15 seconds.
defaultTimeoutMicros :: Int
defaultTimeoutMicros = 15000000

-- | Client with the default base URL and timeout. Use a TLS manager, e.g.
-- @newManager tlsManagerSettings@ from http-client-tls (verifies certificates).
newClient :: T.Text -> Manager -> Either StablecoinHotError SubmitClient
newClient token = newClientWith token defaultBaseUrl defaultTimeoutMicros

newClientWith :: T.Text -> T.Text -> Int -> Manager -> Either StablecoinHotError SubmitClient
newClientWith token baseUrl timeoutMicros manager
  | T.null trimmed = argumentError "missing_token" "A stablecoin.hot API token is required."
  | not (T.isPrefixOf "https://" base || T.isPrefixOf "http://" base) =
      argumentError "invalid_argument" "baseUrl must start with http:// or https://."
  | timeoutMicros <= 0 = argumentError "invalid_argument" "timeout must be positive."
  | otherwise = Right (SubmitClient trimmed base timeoutMicros manager)
  where
    trimmed = T.strip token
    base = T.dropWhileEnd (== '/') (T.strip baseUrl)
    argumentError code msg = Left (StablecoinHotError 0 code [] msg)

-- | POST the payload with a Bearer token. Never throws for HTTP or network
-- failures: they are returned as 'Left'. Redirects are not followed.
submit :: SubmitClient -> Value -> IO (Either StablecoinHotError SubmitResult)
submit client payload =
  case parseRequest (T.unpack (clientBaseUrl client) ++ "/api/v1/submit") of
    Left err -> pure (Left (StablecoinHotError 0 "invalid_argument" [] (show err)))
    Right base -> do
      let request =
            base
              { method = "POST"
              , requestHeaders =
                  [ (hAuthorization, TE.encodeUtf8 ("Bearer " <> clientToken client))
                  , (hContentType, "application/json")
                  , (hAccept, "application/json")
                  , (hUserAgent, "stablecoin-hot-submit-haskell/0.1.0")
                  ]
              , requestBody = RequestBodyLBS (encode payload)
              , redirectCount = 0
              , responseTimeout = responseTimeoutMicro (clientTimeoutMicros client)
              , checkResponse = \_ _ -> pure ()
              }
      outcome <- try (httpLbs request (clientManager client))
      pure $ case outcome of
        Left err -> Left (transportError err)
        Right response -> parseResponse (statusCode (responseStatus response)) (responseBody response)

transportError :: HttpException -> StablecoinHotError
transportError (HttpExceptionRequest _ ResponseTimeout) =
  StablecoinHotError 0 "timeout" [] "Request timed out."
transportError (HttpExceptionRequest _ ConnectionTimeout) =
  StablecoinHotError 0 "timeout" [] "Connection timed out."
transportError err =
  StablecoinHotError 0 "network_error" [] ("Could not reach stablecoin.hot: " ++ show err)

-- | Map an HTTP status and raw body to the SDK result.
parseResponse :: Int -> BL.ByteString -> Either StablecoinHotError SubmitResult
parseResponse status rawBody
  | status < 200 || status >= 300 =
      case eitherDecode rawBody of
        Right (ErrorEnvelope (Just code) issues)
          | not (T.null code) -> Left (StablecoinHotError status (T.unpack code) issues raw)
        Right (ErrorEnvelope _ issues) -> Left (StablecoinHotError status fallback issues raw)
        Left _ -> Left (StablecoinHotError status fallback [] raw)
  | otherwise =
      case eitherDecode rawBody of
        Right result | not (T.null (redirect result)) -> Right result
        _ -> Left (StablecoinHotError status "invalid_response" [] raw)
  where
    raw = TL.unpack (TLE.decodeUtf8With TEE.lenientDecode rawBody)
    fallback = "http_" ++ show status
