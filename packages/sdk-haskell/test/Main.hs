{-# LANGUAGE OverloadedStrings #-}
module Main (main) where

import Control.Concurrent (forkIO)
import Control.Concurrent.MVar (newEmptyMVar, putMVar, takeMVar)
import Control.Exception (bracket)
import Control.Monad (unless)
import Data.Aeson (Value, object, (.=))
import qualified Data.ByteString.Char8 as BC
import qualified Data.ByteString.Lazy.Char8 as BLC
import Data.Either (isLeft)
import qualified Data.Text as T
import Network.HTTP.Client (Manager, defaultManagerSettings, newManager)
import Network.HTTP.Client.TLS (tlsManagerSettings)
import qualified Network.Socket as N
import qualified Network.Socket.ByteString as NB
import StablecoinHotSubmit
import System.Exit (exitFailure)

acme :: Value
acme =
  object
    [ "name" .= ("Acme" :: String)
    , "tagline" .= ("Pay bills with USDC." :: String)
    , "website" .= ("https://acme.test" :: String)
    , "categories" .= (["payments"] :: [String])
    , "contact_email" .= ("a@acme.test" :: String)
    ]

check :: String -> Bool -> IO ()
check label ok = unless ok (putStrLn ("FAIL: " ++ label) >> exitFailure)

codeOf :: Either StablecoinHotError a -> (Int, String)
codeOf (Left e) = (errorStatus e, errorCode e)
codeOf (Right _) = (-1, "ok")

-- | Serve one canned HTTP response on 127.0.0.1 and return the raw request.
withServer :: Int -> String -> (Int -> IO a) -> IO (a, BC.ByteString)
withServer status body action =
  bracket open N.close $ \sock -> do
    port <- N.socketPort sock
    seen <- newEmptyMVar
    _ <- forkIO $ do
      (conn, _) <- N.accept sock
      req <- readRequest conn ""
      NB.sendAll conn $ BC.pack $
        "HTTP/1.1 " ++ show status ++ " X\r\nContent-Type: application/json\r\nContent-Length: "
          ++ show (length body) ++ "\r\nConnection: close\r\n\r\n" ++ body
      N.close conn
      putMVar seen req
    result <- action (fromIntegral port)
    req <- takeMVar seen
    pure (result, req)
  where
    open = do
      sock <- N.socket N.AF_INET N.Stream N.defaultProtocol
      N.bind sock (N.SockAddrInet 0 (N.tupleToHostAddress (127, 0, 0, 1)))
      N.listen sock 1
      pure sock
    readRequest conn acc = do
      chunk <- NB.recv conn 4096
      let acc' = acc <> chunk
          (headers, rest) = BC.breakSubstring "\r\n\r\n" acc'
          len = contentLength headers
      if BC.null chunk || (not (BC.null rest) && BC.length rest - 4 >= len)
        then pure acc'
        else readRequest conn acc'
    contentLength headers =
      case [ BC.dropWhile (== ' ') (BC.drop 15 l) | l <- BC.lines headers, BC.map toLowerAscii (BC.take 15 l) == "content-length:" ] of
        (v : _) -> maybe 0 fst (BC.readInt v)
        [] -> 0
    toLowerAscii c = if c >= 'A' && c <= 'Z' then toEnum (fromEnum c + 32) else c

localClient :: Manager -> Int -> SubmitClient
localClient manager port =
  either (error . show) id $
    newClientWith "sh_dir_test" (T.pack ("http://127.0.0.1:" ++ show port ++ "/")) 5000000 manager

main :: IO ()
main = do
  plain <- newManager defaultManagerSettings
  tls <- newManager tlsManagerSettings

  check "blank token" (codeOf (newClient "   " plain) == (0, "missing_token"))
  check "bad base url" (codeOf (newClientWith "t" "ftp://x" 1 plain) == (0, "invalid_argument"))
  check "bad timeout" (codeOf (newClientWith "t" defaultBaseUrl 0 plain) == (0, "invalid_argument"))

  check "200 parse" $
    parseResponse 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}"
      == Right (SubmitResult "/directory/submit/thanks/" "sub_1")
  check "429" (codeOf (parseResponse 429 "{\"error\":\"rate_limited\"}") == (429, "rate_limited"))
  check "502 html" (codeOf (parseResponse 502 "<html>") == (502, "http_502"))
  check "empty 200" (codeOf (parseResponse 200 "") == (200, "invalid_response"))
  check "blank redirect" (codeOf (parseResponse 200 "{\"redirect\":\"\"}") == (200, "invalid_response"))
  case parseResponse 400 (BLC.pack "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}") of
    Left e -> check "issues" (errorCode e == "invalid_payload" && length (errorIssues e) == 1)
    Right _ -> check "issues" False

  (ok, req) <- withServer 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}" $
    \port -> submit (localClient plain port) acme
  check "mock success" (ok == Right (SubmitResult "/directory/submit/thanks/" "sub_1"))
  check "request line" ("POST /api/v1/submit " `BC.isPrefixOf` req)
  check "bearer header" ("Authorization: Bearer sh_dir_test\r\n" `BC.isInfixOf` req)
  check "json body" ("\"name\":\"Acme\"" `BC.isInfixOf` req)

  (limited, _) <- withServer 429 "{\"error\":\"rate_limited\"}" $ \port -> submit (localClient plain port) acme
  check "mock 429" (codeOf limited == (429, "rate_limited"))

  -- A listener that accepts but never answers must surface as a timeout.
  silent <- bracket
    (do s <- N.socket N.AF_INET N.Stream N.defaultProtocol
        N.bind s (N.SockAddrInet 0 (N.tupleToHostAddress (127, 0, 0, 1)))
        N.listen s 1
        pure s)
    N.close
    (\sock -> do
        port <- N.socketPort sock
        let quick = either (error . show) id $
              newClientWith "t" (T.pack ("http://127.0.0.1:" ++ show port)) 300000 plain
        submit quick acme)
  check ("timeout " ++ show (codeOf silent)) (codeOf silent == (0, "timeout"))

  refused <- submit (localClient plain 1) acme
  check "connection refused" (codeOf refused == (0, "network_error") && isLeft refused)

  live <- either (error . show) (`submit` acme) (newClient "sh_dir_invalid" tls)
  putStrLn ("live status/code: " ++ show (codeOf live))
  check "live 401" (codeOf live == (401, "invalid_token"))

  putStrLn "haskell sdk tests passed"
