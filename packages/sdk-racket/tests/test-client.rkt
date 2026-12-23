#lang racket/base

(require rackunit
         racket/string
         racket/tcp
         "../stablecoin_hot_submit/main.rkt")

(define (stub status body [seen-box #f])
  (lambda (url headers payload timeout-ms)
    (when seen-box
      (set-box! seen-box (hasheq 'url url 'headers headers 'body payload 'timeout timeout-ms)))
    (values status body)))

(define (error-of thunk)
  (with-handlers ([stablecoin-hot-error? values]) (thunk) #f))

(define acme
  (hasheq 'name "Acme"
          'tagline "Pay bills with USDC."
          'website "https://acme.test"
          'categories (list "payments")
          'contact_email "a@acme.test"))

;; Success with an injected transport.
(define seen (box #f))
(define client
  (new-client "sh_dir_test"
              #:transport
              (stub 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}" seen)))
(define result (client-submit client acme))
(check-equal? (hash-ref result 'redirect) "/directory/submit/thanks/")
(check-equal? (hash-ref result 'submission-id) "sub_1")
(check-equal? (hash-ref (unbox seen) 'url) "https://stablecoin.hot/api/v1/submit")
(check-equal? (cdr (assoc "Authorization" (hash-ref (unbox seen) 'headers))) "Bearer sh_dir_test")
(check-true (string-contains? (hash-ref (unbox seen) 'body) "\"name\":\"Acme\""))

;; Error mapping.
(define limited (error-of (lambda () (client-submit (new-client "t" #:transport (stub 429 "{\"error\":\"rate_limited\"}")) acme))))
(check-equal? (stablecoin-hot-error-status limited) 429)
(check-equal? (stablecoin-hot-error-code limited) "rate_limited")

(define invalid
  (error-of (lambda ()
              (client-submit (new-client "t" #:transport (stub 400 "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":\"name\"}]}"))
                             acme))))
(check-equal? (stablecoin-hot-error-code invalid) "invalid_payload")
(check-equal? (length (stablecoin-hot-error-issues invalid)) 1)

(define html (error-of (lambda () (client-submit (new-client "t" #:transport (stub 502 "<html>")) acme))))
(check-equal? (stablecoin-hot-error-code html) "http_502")

(define bad-ok (error-of (lambda () (client-submit (new-client "t" #:transport (stub 200 "")) acme))))
(check-equal? (stablecoin-hot-error-code bad-ok) "invalid_response")

;; Validation.
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (new-client "  ")))) "missing_token")
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (new-client 'nope)))) "missing_token")
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (new-client "t" #:timeout-ms 0)))) "invalid_argument")
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (new-client "t" #:base-url "ftp://x")))) "invalid_argument")
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (client-submit client '(1 2))))) "invalid_payload")
(check-equal? (stablecoin-hot-error-code (error-of (lambda () (client-submit client (hasheq 'when (current-inexact-milliseconds) 'bad (vector)))))) "invalid_payload")

;; Real HTTP round trip through the default transport against a local server.
(define (serve-once listener status body seen-request)
  (thread
   (lambda ()
     (define-values (in out) (tcp-accept listener))
     (define head
       (let loop ([lines '()])
         (define line (read-line in 'return-linefeed))
         (if (or (eof-object? line) (string=? line ""))
             (reverse lines)
             (loop (cons line lines)))))
     (define len
       (for/or ([h (in-list head)])
         (define m (regexp-match #rx"^(?i:content-length): *([0-9]+)" h))
         (and m (string->number (cadr m)))))
     (define request-body (if len (read-string len in) ""))
     (set-box! seen-request (hasheq 'head head 'body request-body))
     (fprintf out "HTTP/1.1 ~a X\r\nContent-Type: application/json\r\nContent-Length: ~a\r\nConnection: close\r\n\r\n~a"
              status (bytes-length (string->bytes/utf-8 body)) body)
     (flush-output out)
     (close-output-port out)
     (close-input-port in))))

(define listener (tcp-listen 0 4 #t "127.0.0.1"))
(define-values (_host port _rh _rp) (tcp-addresses listener #t))
(define base (format "http://127.0.0.1:~a/" port))

(define seen-request (box #f))
(define server (serve-once listener 200 "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_2\"}" seen-request))
(define live (client-submit (new-client "sh_dir_live" #:base-url base) acme))
(thread-wait server)
(check-equal? (hash-ref live 'submission-id) "sub_2")
(define head (hash-ref (unbox seen-request) 'head))
(check-true (string-prefix? (car head) "POST /api/v1/submit HTTP/1.1"))
(check-not-false (member "Authorization: Bearer sh_dir_live" head))
(check-true (string-contains? (hash-ref (unbox seen-request) 'body) "\"name\":\"Acme\""))

(define server-429 (serve-once listener 429 "{\"error\":\"rate_limited\"}" (box #f)))
(define live-429 (error-of (lambda () (client-submit (new-client "t" #:base-url base) acme))))
(thread-wait server-429)
(check-equal? (stablecoin-hot-error-status live-429) 429)
(check-equal? (stablecoin-hot-error-code live-429) "rate_limited")

;; Accepts the connection but never answers: must time out, not hang.
(define silent (thread (lambda () (tcp-accept listener) (sleep 10))))
(define timed-out (error-of (lambda () (client-submit (new-client "t" #:base-url base #:timeout-ms 300) acme))))
(check-equal? (stablecoin-hot-error-code timed-out) "timeout")
(kill-thread silent)
(tcp-close listener)

;; Nothing listening: network_error with status 0.
(define refused (error-of (lambda () (client-submit (new-client "t" #:base-url base #:timeout-ms 2000) acme))))
(check-equal? (stablecoin-hot-error-code refused) "network_error")
(check-equal? (stablecoin-hot-error-status refused) 0)

(displayln "racket sdk tests passed")
