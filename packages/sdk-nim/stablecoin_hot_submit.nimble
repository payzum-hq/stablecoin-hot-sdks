# Homepage: https://stablecoin.hot
# Source: https://github.com/payzum-hq/stablecoin-hot-sdks
# (Nimble has no homepage field; the "web" URL is set in the nim-lang/packages entry.)

version       = "0.1.0"
author        = "stablecoin.hot"
description   = "Submit stablecoin businesses and products to the stablecoin.hot directory using an API token."
license       = "MIT"
srcDir        = "src"
skipDirs      = @["tests"]

requires "nim >= 1.6.0"

task test, "Run the test suite":
  exec "nim c -r -d:ssl --hints:off --path:src tests/test_client.nim"
