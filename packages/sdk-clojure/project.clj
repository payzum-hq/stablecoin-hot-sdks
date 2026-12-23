;; Clojars requires a verified group for new projects; hot.stablecoin is verified
;; through the stablecoin.hot domain (same group as the Maven Central artifact).
(defproject hot.stablecoin/stablecoin-hot-submit "0.1.0"
  :description "Submit listings to the stablecoin.hot directory using an API token."
  :url "https://stablecoin.hot"
  :license {:name "MIT"
            :url "https://opensource.org/licenses/MIT"}
  :scm {:name "git"
        :url "https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot"}
  :dependencies [[org.clojure/clojure "1.11.3"]
                 [org.clojure/data.json "2.5.0"]]
  :source-paths ["src"]
  :test-paths ["test"]
  :deploy-repositories [["clojars" {:url "https://repo.clojars.org"
                                    :sign-releases false}]])
