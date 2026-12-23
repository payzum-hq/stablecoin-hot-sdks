#lang info
(define collection "stablecoin_hot_submit")
;; json, net/http-client, net/url and openssl all ship in the "base" package.
(define deps '("base"))
(define build-deps '("rackunit-lib"))
(define pkg-desc "Submit stablecoin businesses and products to the stablecoin.hot directory using an API token.")
(define version "0.1")
(define pkg-authors '("stablecoin.hot"))
(define license 'MIT)
(define pkg-homepage "https://stablecoin.hot")
(define repository "https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot")
