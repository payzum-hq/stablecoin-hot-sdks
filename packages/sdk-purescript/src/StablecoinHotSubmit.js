// Fetch-based transport. Resolves with { status, body, failure } and never rejects:
// failure is "" on an HTTP response, "timeout" when the request was aborted by
// the timer, or "network_error" for any other fetch failure.
export const postJsonImpl = (url) => (token) => (body) => (timeoutMs) => () => {
  const controller = new AbortController();
  let timedOut = false;
  const timer = setTimeout(() => {
    timedOut = true;
    controller.abort();
  }, timeoutMs);
  return fetch(url, {
    method: "POST",
    redirect: "manual",
    headers: {
      authorization: "Bearer " + token,
      "content-type": "application/json",
      accept: "application/json",
      "user-agent": "stablecoin-hot-submit-purescript/0.1.0",
    },
    body: body,
    signal: controller.signal,
  })
    .then((response) =>
      response.text().then((text) => ({ status: response.status, body: text, failure: "" }))
    )
    .catch((error) => ({
      status: 0,
      body: String(error && error.cause ? error.cause : error),
      failure: timedOut ? "timeout" : "network_error",
    }))
    .finally(() => clearTimeout(timer));
};
