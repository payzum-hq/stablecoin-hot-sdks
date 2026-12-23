import io
import json
import unittest
import urllib.error
import urllib.request
from unittest.mock import patch

from stablecoin_hot_submit import StablecoinHotError, SubmitClient


class FakeResponse:
    def __init__(self, status: int, body: dict) -> None:
        self.status = status
        self._body = json.dumps(body).encode("utf-8")

    def read(self) -> bytes:
        return self._body

    def __enter__(self) -> "FakeResponse":
        return self

    def __exit__(self, *args: object) -> bool:
        return False


class SubmitClientTest(unittest.TestCase):
    def test_submits_with_bearer_token(self) -> None:
        captured = {}

        def fake_urlopen(request: urllib.request.Request, timeout: float) -> FakeResponse:
            captured["request"] = request
            captured["timeout"] = timeout
            return FakeResponse(200, {"redirect": "/directory/submit/thanks/", "submission_id": "sub_1"})

        with patch("urllib.request.urlopen", side_effect=fake_urlopen):
            result = SubmitClient("sh_dir_test").submit(
                {
                    "name": "Acme",
                    "tagline": "Pay bills with USDC.",
                    "website": "https://acme.test",
                    "categories": ["payments"],
                    "contact_email": "founder@acme.test",
                }
            )
        self.assertEqual(result.redirect, "/directory/submit/thanks/")
        self.assertEqual(result.submission_id, "sub_1")
        request = captured["request"]
        self.assertEqual(request.full_url, "https://stablecoin.hot/api/v1/submit")
        self.assertEqual(request.get_header("Authorization"), "Bearer sh_dir_test")
        self.assertIn(b'"name":"Acme"', request.data)

    def test_maps_rate_limit_error(self) -> None:
        error_body = io.BytesIO(json.dumps({"error": "rate_limited"}).encode("utf-8"))
        http_error = urllib.error.HTTPError(
            "https://stablecoin.hot/api/v1/submit", 429, "Too Many Requests", {}, error_body
        )
        with patch("urllib.request.urlopen", side_effect=http_error):
            with self.assertRaises(StablecoinHotError) as ctx:
                SubmitClient("sh_dir_test").submit({"name": "Acme"})
        self.assertEqual(ctx.exception.status, 429)
        self.assertEqual(ctx.exception.code, "rate_limited")

    def test_requires_token(self) -> None:
        with self.assertRaises(StablecoinHotError):
            SubmitClient("")

    def test_rejects_non_positive_timeout(self) -> None:
        with self.assertRaises(StablecoinHotError) as ctx:
            SubmitClient("sh_dir_test", timeout=0)
        self.assertEqual(ctx.exception.code, "invalid_options")


if __name__ == "__main__":
    unittest.main()
