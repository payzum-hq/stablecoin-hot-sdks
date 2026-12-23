stub_transport <- function(status, content) {
  function(url, headers, body, timeout) list(status_code = status, content = content)
}

testthat::test_that("submits with bearer token", {
  seen <- NULL
  client <- submit_client("sh_dir_test", transport = function(url, headers, body, timeout) {
    seen <<- list(url = url, headers = headers, body = body, timeout = timeout)
    list(status_code = 200L, content = '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}')
  })
  result <- submit_listing(client, list(
    name = "Acme", tagline = "Pay bills with USDC.", website = "https://acme.test",
    categories = list("payments"), contact_email = "a@acme.test"
  ))
  testthat::expect_equal(result$redirect, "/directory/submit/thanks/")
  testthat::expect_equal(result$submission_id, "sub_1")
  testthat::expect_equal(seen$url, "https://stablecoin.hot/api/v1/submit")
  testthat::expect_equal(unname(seen$headers[["Authorization"]]), "Bearer sh_dir_test")
  testthat::expect_match(seen$body, '"categories":["payments"]', fixed = TRUE)
})

testthat::test_that("parses raw-vector bodies as returned by curl", {
  raw_body <- charToRaw('{"redirect":"/directory/submit/thanks/","submission_id":"sub_2"}')
  client <- submit_client("sh_dir_test", transport = stub_transport(200L, raw_body))
  testthat::expect_equal(submit_listing(client, list(name = "Acme"))$submission_id, "sub_2")
})

testthat::test_that("maps rate limit errors", {
  client <- submit_client("sh_dir_test", transport = stub_transport(429L, '{"error":"rate_limited"}'))
  err <- tryCatch(submit_listing(client, list(name = "Acme")), stablecoin_hot_error = identity)
  testthat::expect_s3_class(err, "stablecoin_hot_error")
  testthat::expect_equal(err$status, 429L)
  testthat::expect_equal(err$code, "rate_limited")
})

testthat::test_that("exposes validation issues", {
  body <- charToRaw('{"error":"invalid_payload","issues":[{"path":["website"],"message":"bad"}]}')
  client <- submit_client("sh_dir_test", transport = stub_transport(400L, body))
  err <- tryCatch(submit_listing(client, list(name = "Acme")), stablecoin_hot_error = identity)
  testthat::expect_equal(err$code, "invalid_payload")
  testthat::expect_length(err$issues, 1)
})

testthat::test_that("rejects malformed responses", {
  client <- submit_client("sh_dir_test", transport = stub_transport(200L, "<html>oops</html>"))
  err <- tryCatch(submit_listing(client, list(name = "Acme")), stablecoin_hot_error = identity)
  testthat::expect_equal(err$code, "invalid_response")
  client <- submit_client("sh_dir_test", transport = stub_transport(502L, ""))
  err <- tryCatch(submit_listing(client, list(name = "Acme")), stablecoin_hot_error = identity)
  testthat::expect_equal(err$code, "http_502")
})

testthat::test_that("validates inputs", {
  testthat::expect_error(submit_client("  "), class = "stablecoin_hot_error")
  testthat::expect_error(submit_client("t", timeout = 0), class = "stablecoin_hot_error")
  testthat::expect_error(submit_client("t", timeout = Inf), class = "stablecoin_hot_error")
  testthat::expect_error(submit_client("t", base_url = "ftp://x"), class = "stablecoin_hot_error")
  client <- submit_client("t", transport = stub_transport(200L, "{}"))
  testthat::expect_error(submit_listing(client, list("unnamed")), class = "stablecoin_hot_error")
  testthat::expect_error(submit_listing(list(token = "t"), list(name = "A")), class = "stablecoin_hot_error")
})

testthat::test_that("network errors are mapped", {
  client <- submit_client("t", base_url = "http://127.0.0.1:1", timeout = 5)
  err <- tryCatch(submit_listing(client, list(name = "Acme")), stablecoin_hot_error = identity)
  testthat::expect_equal(err$status, 0L)
  testthat::expect_equal(err$code, "network_error")
})
