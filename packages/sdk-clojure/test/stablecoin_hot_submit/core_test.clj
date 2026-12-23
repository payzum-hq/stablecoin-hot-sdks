(ns stablecoin-hot-submit.core-test
  (:require [clojure.test :refer [deftest is testing]]
            [stablecoin-hot-submit.core :as sdk])
  (:import (com.sun.net.httpserver HttpServer HttpHandler)
           (java.net InetSocketAddress ServerSocket)
           (java.nio.charset StandardCharsets)))

(defn- with-server
  "Runs a local HTTP server answering every request with status/response-body."
  [status response-body f]
  (let [server (HttpServer/create (InetSocketAddress. "127.0.0.1" 0) 0)
        seen (atom nil)]
    (.createContext server "/api/v1/submit"
                    (reify HttpHandler
                      (handle [_ exchange]
                        (let [body (String. (.readAllBytes (.getRequestBody exchange)) StandardCharsets/UTF_8)]
                          (reset! seen {:auth (.getFirst (.getRequestHeaders exchange) "Authorization")
                                        :method (.getRequestMethod exchange)
                                        :body body}))
                        (let [bytes (.getBytes ^String response-body StandardCharsets/UTF_8)]
                          (.set (.getResponseHeaders exchange) "Content-Type" "application/json")
                          (.sendResponseHeaders exchange status (if (zero? (alength bytes)) -1 (alength bytes)))
                          (.write (.getResponseBody exchange) bytes)
                          (.close (.getResponseBody exchange))))))
    (.start server)
    (try
      (f (str "http://127.0.0.1:" (.getPort (.getAddress server)) "/") seen)
      (finally (.stop server 0)))))

(defn- error-data [thunk]
  (try (thunk) nil (catch clojure.lang.ExceptionInfo e (ex-data e))))

(def ^:private acme {:name "Acme" :tagline "Pay bills with USDC."
                     :website "https://acme.test" :categories ["payments"]
                     :contact_email "a@acme.test"})

(deftest submits-with-bearer-token
  (with-server 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}"
    (fn [base-url seen]
      (let [result (sdk/submit (sdk/new-client "sh_dir_test" :base-url base-url) acme)]
        (is (= {:redirect "/directory/submit/thanks/" :submission_id "sub_1"} result))
        (is (= "POST" (:method @seen)))
        (is (= "Bearer sh_dir_test" (:auth @seen)))
        (is (re-find #"\"name\":\"Acme\"" (:body @seen)))))))

(deftest maps-api-errors
  (testing "rate limit"
    (with-server 429 "{\"error\":\"rate_limited\"}"
      (fn [base-url _]
        (let [data (error-data #(sdk/submit (sdk/new-client "t" :base-url base-url) acme))]
          (is (= 429 (:status data)))
          (is (= "rate_limited" (:code data)))))))
  (testing "validation issues"
    (with-server 400 "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}"
      (fn [base-url _]
        (let [data (error-data #(sdk/submit (sdk/new-client "t" :base-url base-url) acme))]
          (is (= "invalid_payload" (:code data)))
          (is (= [{:path "name"}] (:issues data)))))))
  (testing "non-JSON error body"
    (with-server 502 "<html>bad gateway</html>"
      (fn [base-url _]
        (is (= "http_502" (:code (error-data #(sdk/submit (sdk/new-client "t" :base-url base-url) acme))))))))
  (testing "redirects are not followed"
    (with-server 302 ""
      (fn [base-url _]
        (is (= "http_302" (:code (error-data #(sdk/submit (sdk/new-client "t" :base-url base-url) acme))))))))
  (testing "2xx without redirect"
    (with-server 200 ""
      (fn [base-url _]
        (is (= "invalid_response" (:code (error-data #(sdk/submit (sdk/new-client "t" :base-url base-url) acme)))))))))

(deftest maps-transport-errors
  (let [port (with-open [s (ServerSocket. 0)] (.getLocalPort s))
        data (error-data #(sdk/submit (sdk/new-client "t" :base-url (str "http://127.0.0.1:" port)) acme))]
    (is (= "network_error" (:code data)))
    (is (= 0 (:status data)))))

(deftest validation
  (is (= "missing_token" (:code (error-data #(sdk/new-client "  ")))))
  (is (= "missing_token" (:code (error-data #(sdk/new-client nil)))))
  (is (= "invalid_argument" (:code (error-data #(sdk/new-client "t" :timeout-ms 0)))))
  (is (= "invalid_argument" (:code (error-data #(sdk/new-client "t" :timeout-ms 0.5)))))
  (is (= "invalid_argument" (:code (error-data #(sdk/new-client "t" :timeout-ms ##NaN)))))
  (is (= "invalid_argument" (:code (error-data #(sdk/new-client "t" :base-url "ftp://x")))))
  (is (= "invalid_argument" (:code (error-data #(sdk/submit (sdk/new-client "t" :base-url "http://bad host") acme)))))
  (is (= "invalid_payload" (:code (error-data #(sdk/submit (sdk/new-client "t") [1 2])))))
  (is (= "invalid_payload" (:code (error-data #(sdk/submit (sdk/new-client "t") {:x (Object.)}))))))
