(ns stablecoin-hot-submit.core
  "Clojure SDK for POST https://stablecoin.hot/api/v1/submit.

  Homepage: https://stablecoin.hot
  Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot"
  (:require [clojure.data.json :as json]
            [clojure.string :as str])
  (:import (java.io IOException)
           (java.net URI)
           (java.net.http HttpClient HttpClient$Redirect HttpRequest HttpRequest$BodyPublishers
                          HttpResponse HttpResponse$BodyHandlers HttpTimeoutException)
           (java.time Duration)))

(def default-base-url "https://stablecoin.hot")
(def ^:private user-agent "stablecoin-hot-submit-clojure/0.1.0")

(defn- fail
  "Throws ex-info whose ex-data is {:status :code :issues :body}; status 0 means
  the request never produced an HTTP response."
  ([message] (fail message {}))
  ([message data]
   (throw (ex-info message (merge {:status 0 :code "request_failed" :issues [] :body nil} data)))))

(defn- valid-timeout? [timeout-ms]
  (and (number? timeout-ms)
       (not (Double/isNaN (double timeout-ms)))
       (not (Double/isInfinite (double timeout-ms)))
       ;; Duration/ofMillis truncates to whole milliseconds and rejects zero.
       (>= timeout-ms 1)))

(defn new-client
  "Create a client with an API token from https://stablecoin.hot/developers/.
  Options: :base-url (default https://stablecoin.hot), :timeout-ms (default 15000)."
  [token & {:keys [base-url timeout-ms] :or {base-url default-base-url timeout-ms 15000}}]
  (let [trimmed (if (string? token) (str/trim token) "")
        normalized (if (string? base-url) (str/replace (str/trim base-url) #"/+$" "") "")]
    (when (str/blank? trimmed)
      (fail "A stablecoin.hot API token is required." {:code "missing_token"}))
    (when-not (valid-timeout? timeout-ms)
      (fail "timeout-ms must be a finite number >= 1." {:code "invalid_argument"}))
    (when-not (re-matches #"(?i)https?://[^/\s]+.*" normalized)
      (fail "base-url must start with http:// or https://." {:code "invalid_argument"}))
    {:token trimmed
     :base-url normalized
     :timeout-ms (long timeout-ms)
     :http-client (-> (HttpClient/newBuilder)
                      (.connectTimeout (Duration/ofMillis (long timeout-ms)))
                      ;; A POST must not be silently replayed as GET; 3xx surfaces as http_3xx.
                      (.followRedirects HttpClient$Redirect/NEVER)
                      (.build))}))

(defn- parse-body [raw]
  (when-not (str/blank? raw)
    (try
      (json/read-str raw :key-fn keyword)
      ;; A non-JSON body (proxy HTML page, truncated response) is reported by the
      ;; caller as http_<status> or invalid_response.
      (catch Exception _ nil))))

(defn- http-post
  "Returns [status raw-body]; throws ex-info with :code timeout/network_error."
  [client url body]
  (try
    (let [request (-> (HttpRequest/newBuilder (URI/create url))
                      (.timeout (Duration/ofMillis (:timeout-ms client)))
                      (.header "Authorization" (str "Bearer " (:token client)))
                      (.header "Content-Type" "application/json")
                      (.header "Accept" "application/json")
                      (.header "User-Agent" user-agent)
                      (.POST (HttpRequest$BodyPublishers/ofString body))
                      (.build))
          ^HttpResponse response (.send ^HttpClient (:http-client client) request
                                        (HttpResponse$BodyHandlers/ofString))]
      [(.statusCode response) (str (.body response))])
    (catch HttpTimeoutException _
      (fail "Request timed out." {:code "timeout"}))
    (catch IOException e
      (fail (str "Could not reach stablecoin.hot: " (.getMessage e)) {:code "network_error"}))
    (catch IllegalArgumentException e
      (fail (str "Invalid request URL: " (.getMessage e)) {:code "invalid_argument"}))
    (catch InterruptedException e
      (.interrupt (Thread/currentThread))
      (fail (str "Request was interrupted: " (.getMessage e)) {:code "network_error"}))))

(defn- error-code [decoded status]
  (let [code (when (map? decoded) (:error decoded))]
    (if (and (string? code) (not (str/blank? code))) code (str "http_" status))))

(defn submit
  "Submit a listing payload (map) to POST /api/v1/submit.
  Returns {:redirect ... :submission_id ...}. Never retries; on failure throws
  ex-info with ex-data {:status int :code string :issues vector :body parsed}."
  [client payload]
  (when-not (map? payload)
    (fail "Submission payload must be a map." {:code "invalid_payload"}))
  (let [body (try
               (json/write-str payload)
               (catch Exception e
                 (fail (str "Could not encode payload: " (.getMessage e)) {:code "invalid_payload"})))
        [status raw] (http-post client (str (:base-url client) "/api/v1/submit") body)
        decoded (parse-body raw)]
    (when (or (< status 200) (>= status 300))
      (let [code (error-code decoded status)
            issues (when (map? decoded) (:issues decoded))]
        (fail (str "Submission failed: " code)
              {:status status :code code :body decoded
               :issues (if (sequential? issues) (vec issues) [])})))
    (let [redirect (when (map? decoded) (:redirect decoded))
          submission-id (when (map? decoded) (:submission_id decoded))]
      (when-not (and (string? redirect) (not (str/blank? redirect)))
        (fail "Unexpected response from the submit API."
              {:status status :code "invalid_response" :body decoded}))
      {:redirect redirect
       :submission_id (if (string? submission-id) submission-id "")})))
