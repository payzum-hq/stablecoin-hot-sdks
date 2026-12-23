#lang racket/base

;; Racket SDK for submitting listings to https://stablecoin.hot with an API token.
;; Homepage: https://stablecoin.hot
;; Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

(require json
         net/http-client
         net/url
         openssl
         racket/port
         racket/string)

(provide new-client
         client-submit
         (struct-out stablecoin-hot-error)
         default-base-url)

(define default-base-url "https://stablecoin.hot")
(define user-agent "stablecoin-hot-submit-racket/0.1.0")

;; status: HTTP status (0 for network/timeout failures); code: API error code;
;; issues: validation issues returned with invalid_payload; body: raw response.
(struct stablecoin-hot-error exn:fail (status code issues body)
  #:transparent)

(define (fail message [status 0] [code "request_failed"] [issues '()] [body #f])
  (raise (stablecoin-hot-error message (current-continuation-marks) status code issues body)))

(define (new-client token
                    #:base-url [base-url default-base-url]
                    #:timeout-ms [timeout-ms 15000]
                    #:transport [transport #f])
  (define trimmed (if (string? token) (string-trim token) ""))
  (when (string=? trimmed "")
    (fail "A stablecoin.hot API token is required." 0 "missing_token"))
  (unless (and (exact-integer? timeout-ms) (> timeout-ms 0))
    (fail "timeout-ms must be a positive integer." 0 "invalid_argument"))
  (unless (string? base-url)
    (fail "base-url must be a string." 0 "invalid_argument"))
  (define normalized (regexp-replace #rx"/+$" (string-trim base-url) ""))
  (unless (regexp-match? #rx"^https?://[^/]+" normalized)
    (fail "base-url must start with http:// or https://." 0 "invalid_argument"))
  (unless (or (not transport) (procedure-arity-includes? transport 4))
    (fail "transport must be a procedure of 4 arguments." 0 "invalid_argument"))
  (hasheq 'token trimmed
          'base-url normalized
          'timeout-ms timeout-ms
          'transport transport))

(define (request-target parsed)
  (define target
    (url->string (url #f #f #f #f #t (url-path parsed) (url-query parsed) #f)))
  (if (string=? target "") "/" target))

(define (parse-status status-line)
  (define m (regexp-match #rx#"^HTTP/[0-9.]+ ([0-9][0-9][0-9])" status-line))
  (if m (string->number (bytes->string/utf-8 (cadr m))) 0))

(define (perform-request parsed header-lines body)
  (define https? (string=? (url-scheme parsed) "https"))
  (define-values (status-line _headers in)
    (http-sendrecv (url-host parsed)
                   (request-target parsed)
                   #:port (or (url-port parsed) (if https? 443 80))
                   ;; A secure context verifies the server certificate and host name;
                   ;; plain #t would accept any certificate.
                   #:ssl? (and https? (ssl-secure-client-context))
                   #:method #"POST"
                   #:data body
                   #:headers header-lines))
  (define raw (port->string in))
  (close-input-port in)
  (cons (parse-status status-line) raw))

;; http-sendrecv has no timeout of its own, so the request runs in a thread under
;; a dedicated custodian that is shut down when the deadline passes.
(define (default-transport url-string headers body timeout-ms)
  (define parsed (string->url url-string))
  (define header-lines
    (for/list ([h (in-list (cons (cons "User-Agent" user-agent) headers))])
      (format "~a: ~a" (car h) (cdr h))))
  (define results (make-channel))
  (define cust (make-custodian))
  (parameterize ([current-custodian cust])
    (thread
     (lambda ()
       (channel-put results
                    (with-handlers ([exn:fail? values])
                      (perform-request parsed header-lines body))))))
  (define outcome (sync/timeout (/ timeout-ms 1000.0) results))
  (custodian-shutdown-all cust)
  (cond
    [(not outcome) (fail "Request timed out." 0 "timeout")]
    [(exn? outcome)
     (fail (format "Could not reach stablecoin.hot: ~a" (exn-message outcome)) 0 "network_error")]
    [else (values (car outcome) (cdr outcome))]))

(define (decode-json raw)
  (with-handlers ([exn:fail? (lambda (_) #f)])
    (define value (string->jsexpr raw))
    (if (eof-object? value) #f value)))

(define (json-string-field decoded key)
  (and (hash? decoded)
       (string? (hash-ref decoded key #f))
       (hash-ref decoded key)))

(define (client-submit client payload)
  (unless (hash? payload)
    (fail "Submission payload must be a hash." 0 "invalid_payload"))
  (unless (jsexpr? payload)
    (fail "Submission payload must be JSON-serializable (symbol keys, JSON values)." 0 "invalid_payload"))
  (define body (jsexpr->string payload))
  (define url-string (format "~a/api/v1/submit" (hash-ref client 'base-url)))
  (define headers
    (list (cons "Authorization" (format "Bearer ~a" (hash-ref client 'token)))
          (cons "Content-Type" "application/json")
          (cons "Accept" "application/json")))
  (define transport (or (hash-ref client 'transport) default-transport))
  (define-values (status raw)
    (transport url-string headers body (hash-ref client 'timeout-ms)))
  (define decoded (decode-json raw))
  (unless (and (exact-integer? status) (>= status 200) (< status 300))
    (define error-code (json-string-field decoded 'error))
    (define code
      (if (and error-code (not (string=? error-code ""))) error-code (format "http_~a" status)))
    (define issues
      (if (and (hash? decoded) (list? (hash-ref decoded 'issues #f)))
          (hash-ref decoded 'issues)
          '()))
    (fail (format "Submission failed: ~a" code) status code issues raw))
  (define redirect (json-string-field decoded 'redirect))
  (unless (and redirect (not (string=? redirect "")))
    (fail "Unexpected response from the submit API." status "invalid_response" '() raw))
  (hasheq 'redirect redirect
          'submission-id (or (json-string-field decoded 'submission_id) "")))
