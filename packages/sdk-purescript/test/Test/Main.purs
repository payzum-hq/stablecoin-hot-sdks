module Test.Main where

import Prelude

import Data.Argonaut.Core (Json, fromArray, fromObject, fromString)
import Data.Array (length)
import Data.Either (Either(..))
import Data.Tuple (Tuple(..))
import Effect (Effect)
import Effect.Aff (Aff, launchAff_)
import Effect.Class (liftEffect)
import Effect.Class.Console (log)
import Effect.Exception (throw)
import Foreign.Object as Obj
import StablecoinHotSubmit as S

check :: String -> Boolean -> Aff Unit
check label ok = unless ok (liftEffect (throw ("FAIL: " <> label)))

codeOf :: forall a. Either S.SubmitError a -> String
codeOf = case _ of
  Left e -> show e.status <> ":" <> e.code
  Right _ -> "ok"

acme :: Json
acme = fromObject $ Obj.fromFoldable
  [ Tuple "name" (fromString "Acme")
  , Tuple "tagline" (fromString "Pay bills with USDC.")
  , Tuple "website" (fromString "https://acme.test")
  , Tuple "categories" (fromArray [ fromString "payments" ])
  , Tuple "contact_email" (fromString "a@acme.test")
  ]

clientFor :: String -> String -> Int -> Aff S.SubmitClient
clientFor token base timeout = case S.newClientWith token base timeout of
  Right c -> pure c
  Left e -> liftEffect (throw ("unexpected: " <> e.body))

main :: Effect Unit
main = launchAff_ do
  check "blank token" (codeOf (S.newClient "   ") == "0:missing_token")
  check "bad base url" (codeOf (S.newClientWith "t" "ftp://x" 1000) == "0:invalid_argument")
  check "bad timeout" (codeOf (S.newClientWith "t" S.defaultBaseUrl 0) == "0:invalid_argument")

  check "success" $ S.parseResponse 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}"
    == Right { redirect: "/directory/submit/thanks/", submissionId: "sub_1" }
  check "missing id" (S.parseResponse 201 "{\"redirect\":\"/x\"}" == Right { redirect: "/x", submissionId: "" })
  check "429" (codeOf (S.parseResponse 429 "{\"error\":\"rate_limited\"}") == "429:rate_limited")
  check "502 html" (codeOf (S.parseResponse 502 "<html>") == "502:http_502")
  check "empty 200" (codeOf (S.parseResponse 200 "") == "200:invalid_response")
  check "blank redirect" (codeOf (S.parseResponse 200 "{\"redirect\":\"\"}") == "200:invalid_response")
  case S.parseResponse 400 "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}" of
    Left e -> check "issues" (e.code == "invalid_payload" && length e.issues == 1)
    Right _ -> check "issues" false

  refused <- clientFor "t" "http://127.0.0.1:1" 2000 >>= \c -> S.submit c acme
  check ("connection refused: " <> codeOf refused) (codeOf refused == "0:network_error")

  -- 10.255.255.1 is a non-routable address, so the connect hangs until the timer aborts.
  slow <- clientFor "t" "http://10.255.255.1" 200 >>= \c -> S.submit c acme
  check ("timeout: " <> codeOf slow) (codeOf slow == "0:timeout")

  live <- clientFor "sh_dir_invalid" S.defaultBaseUrl S.defaultTimeoutMs >>= \c -> S.submit c acme
  log ("live: " <> codeOf live)
  check "live 401" (codeOf live == "401:invalid_token")

  log "purescript sdk tests passed"
