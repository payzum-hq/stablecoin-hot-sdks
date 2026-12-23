from __future__ import annotations

import json
import urllib.error
import urllib.request
from dataclasses import dataclass
from typing import Any, Mapping

DEFAULT_BASE_URL = "https://stablecoin.hot"
USER_AGENT = "stablecoin-hot-submit-python/0.1.0"


@dataclass(frozen=True)
class SubmitResult:
    redirect: str
    submission_id: str


class StablecoinHotError(Exception):
    def __init__(
        self,
        message: str,
        *,
        status: int = 0,
        code: str = "request_failed",
        issues: list[Any] | None = None,
        body: Any = None,
    ) -> None:
        super().__init__(message)
        self.status = status
        self.code = code
        self.issues = issues or []
        self.body = body


class SubmitClient:
    """Client for POST https://stablecoin.hot/api/v1/submit.

    Create a token at https://stablecoin.hot/developers/ (Google sign-in).
    """

    def __init__(
        self,
        token: str,
        *,
        base_url: str = DEFAULT_BASE_URL,
        timeout: float = 15.0,
    ) -> None:
        if not isinstance(token, str) or not token.strip():
            raise StablecoinHotError("A stablecoin.hot API token is required.", code="missing_token")
        self.token = token.strip()
        if not isinstance(timeout, (int, float)) or timeout <= 0:
            raise StablecoinHotError("timeout must be a positive number of seconds.", code="invalid_options")
        self.base_url = base_url.rstrip("/")
        self.timeout = float(timeout)

    def submit(self, payload: Mapping[str, Any]) -> SubmitResult:
        if not isinstance(payload, Mapping):
            raise StablecoinHotError("Submission payload must be a mapping.", code="invalid_payload")
        raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
        request = urllib.request.Request(
            f"{self.base_url}/api/v1/submit",
            data=raw,
            method="POST",
            headers={
                "Authorization": f"Bearer {self.token}",
                "Content-Type": "application/json",
                "Accept": "application/json",
                "User-Agent": USER_AGENT,
            },
        )
        try:
            with urllib.request.urlopen(request, timeout=self.timeout) as response:
                status = response.status
                text = response.read().decode("utf-8", errors="replace")
        except urllib.error.HTTPError as exc:
            raise _http_error(exc) from exc
        except (urllib.error.URLError, TimeoutError, OSError) as exc:
            raise StablecoinHotError("Could not reach stablecoin.hot.", code="network_error") from exc

        if status < 200 or status >= 300:
            raise StablecoinHotError(f"Unexpected HTTP {status}.", status=status, code="invalid_response")
        body = _parse_json(text)
        if not isinstance(body, dict) or not isinstance(body.get("redirect"), str):
            raise StablecoinHotError(
                "Unexpected response from the submit API.",
                status=status,
                code="invalid_response",
                body=body,
            )
        submission_id = body.get("submission_id")
        return SubmitResult(
            redirect=body["redirect"],
            submission_id=submission_id if isinstance(submission_id, str) else "",
        )


def _http_error(exc: urllib.error.HTTPError) -> StablecoinHotError:
    body = _parse_json(exc.read().decode("utf-8", errors="replace"))
    error = body.get("error") if isinstance(body, dict) else None
    code = error if isinstance(error, str) and error else f"http_{exc.code}"
    issues = body.get("issues") if isinstance(body, dict) else None
    return StablecoinHotError(
        f"Submission failed: {code}",
        status=exc.code,
        code=code,
        issues=issues if isinstance(issues, list) else [],
        body=body,
    )


def _parse_json(text: str) -> Any:
    if not text:
        return None
    try:
        return json.loads(text)
    except json.JSONDecodeError:
        return None
