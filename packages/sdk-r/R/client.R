#' Create a stablecoin.hot submit client
#'
#' @param token API token created at <https://stablecoin.hot/developers/>.
#' @param base_url API host, defaults to <https://stablecoin.hot>.
#' @param timeout Request timeout in seconds.
#' @param transport Optional function for tests; receives url, headers, body and
#'   timeout and returns list(status_code, content) where content is a
#'   character string or raw vector.
#' @return A `stablecoin_hot_client` object.
#' @export
submit_client <- function(token, base_url = "https://stablecoin.hot",
                          timeout = 15, transport = NULL) {
  if (!is.character(token) || length(token) != 1 || is.na(token) || !nzchar(trimws(token))) {
    stop(stablecoin_error("A stablecoin.hot API token is required.", code = "missing_token"))
  }
  if (!is.numeric(timeout) || length(timeout) != 1 || !is.finite(timeout) || timeout <= 0) {
    stop(stablecoin_error("timeout must be a positive, finite number of seconds.", code = "invalid_argument"))
  }
  if (!is.character(base_url) || length(base_url) != 1 || !grepl("^https?://[^/]+", base_url)) {
    stop(stablecoin_error("base_url must be an http(s) URL.", code = "invalid_argument"))
  }
  if (!is.null(transport) && !is.function(transport)) {
    stop(stablecoin_error("transport must be a function or NULL.", code = "invalid_argument"))
  }
  structure(
    list(
      token = trimws(token),
      base_url = sub("/+$", "", base_url),
      timeout = timeout,
      transport = transport
    ),
    class = "stablecoin_hot_client"
  )
}

stablecoin_error <- function(message, status = 0L, code = "request_failed",
                             issues = list(), body = NULL) {
  structure(
    list(message = message, call = NULL, status = as.integer(status), code = code,
         issues = issues, body = body),
    class = c("stablecoin_hot_error", "error", "condition")
  )
}

#' Submit a listing to POST /api/v1/submit
#'
#' @param client Client created with [submit_client()].
#' @param payload Named list matching the directory submission payload.
#' @return A list with `redirect` and `submission_id`.
#' @export
submit_listing <- function(client, payload) {
  if (!inherits(client, "stablecoin_hot_client")) {
    stop(stablecoin_error("client must be created with submit_client().", code = "invalid_argument"))
  }
  if (!is.list(payload) || is.null(names(payload)) || any(!nzchar(names(payload)))) {
    stop(stablecoin_error("Submission payload must be a named list.", code = "invalid_payload"))
  }
  body <- as.character(jsonlite::toJSON(payload, auto_unbox = TRUE, null = "null"))
  url <- paste0(client$base_url, "/api/v1/submit")
  headers <- c(
    Authorization = paste("Bearer", client$token),
    `Content-Type` = "application/json",
    Accept = "application/json",
    `User-Agent` = "stablecoin-hot-submit-r/0.1.0"
  )
  transport <- if (is.function(client$transport)) client$transport else default_transport
  response <- transport(url, headers, body, client$timeout)
  parse_submit_response(response)
}

parse_submit_response <- function(response) {
  status <- suppressWarnings(as.integer(response[["status_code"]]))
  raw <- response_text(response[["content"]])
  decoded <- if (nzchar(raw)) {
    tryCatch(jsonlite::fromJSON(raw, simplifyVector = FALSE), error = function(e) NULL)
  } else {
    NULL
  }
  if (length(status) != 1 || is.na(status) || status < 200L || status >= 300L) {
    shown <- if (length(status) == 1 && !is.na(status)) status else 0L
    code <- json_string(decoded, "error")
    if (is.null(code)) code <- paste0("http_", shown)
    issues <- if (is.list(decoded) && is.list(decoded[["issues"]])) decoded[["issues"]] else list()
    stop(stablecoin_error(paste0("Submission failed: ", code), status = shown, code = code,
                          issues = issues, body = decoded))
  }
  redirect <- json_string(decoded, "redirect")
  if (is.null(redirect)) {
    stop(stablecoin_error("Unexpected response from the submit API.",
                          status = status, code = "invalid_response", body = decoded))
  }
  id <- json_string(decoded, "submission_id")
  list(redirect = redirect, submission_id = if (is.null(id)) "" else id)
}

# `[[` with exact matching: `$` would partially match keys such as "errors".
json_string <- function(decoded, key) {
  if (!is.list(decoded) || is.null(names(decoded))) return(NULL)
  value <- decoded[[key, exact = TRUE]]
  if (is.character(value) && length(value) == 1 && !is.na(value) && nzchar(value)) value else NULL
}

response_text <- function(content) {
  if (is.null(content)) return("")
  if (is.raw(content)) return(rawToChar(content))
  if (is.character(content) && length(content) == 1 && !is.na(content)) return(content)
  ""
}

default_transport <- function(url, headers, body, timeout) {
  handle <- curl::new_handle()
  # Millisecond options: integer-second options would truncate 0.5 to 0 (= no timeout).
  timeout_ms <- max(1L, as.integer(ceiling(timeout * 1000)))
  curl::handle_setopt(
    handle,
    post = TRUE,
    postfields = body,
    timeout_ms = timeout_ms,
    connecttimeout_ms = timeout_ms
  )
  curl::handle_setheaders(handle, .list = as.list(headers))
  tryCatch(
    curl::curl_fetch_memory(url, handle = handle),
    error = function(e) {
      message <- conditionMessage(e)
      code <- if (grepl("timed? ?out", message, ignore.case = TRUE)) "timeout" else "network_error"
      stop(stablecoin_error(paste0("Could not reach stablecoin.hot: ", message), code = code))
    }
  )
}
