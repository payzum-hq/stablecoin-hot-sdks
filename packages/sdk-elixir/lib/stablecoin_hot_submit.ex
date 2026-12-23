defmodule StablecoinHotSubmit do
  @moduledoc """
  Elixir SDK for submitting listings to https://stablecoin.hot with an API
  token created at https://stablecoin.hot/developers/.

  Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot
  """

  defmodule SubmitResult do
    @moduledoc "Successful submission: redirect target and server-assigned id."
    @enforce_keys [:redirect, :submission_id]
    defstruct [:redirect, :submission_id]

    @type t :: %__MODULE__{redirect: String.t(), submission_id: String.t()}
  end

  defmodule Error do
    @moduledoc """
    Failure returned (or raised by `Client.new/2`). `status` is 0 for
    network/timeout failures; `issues` carries validation issues for
    `invalid_payload`.
    """
    defexception message: "request failed",
                 status: 0,
                 code: "request_failed",
                 issues: [],
                 body: nil

    @type t :: %__MODULE__{
            message: String.t(),
            status: non_neg_integer(),
            code: String.t(),
            issues: list(),
            body: term()
          }
  end

  defmodule Client do
    @moduledoc "Client for POST https://stablecoin.hot/api/v1/submit."

    alias StablecoinHotSubmit.{Error, SubmitResult}

    @default_base_url "https://stablecoin.hot"
    @user_agent "stablecoin-hot-submit-elixir/0.1.0"

    @enforce_keys [:token, :base_url, :timeout_ms, :http_client]
    defstruct [:token, :base_url, :timeout_ms, :http_client]

    @typedoc "Injectable HTTP function: (url, headers, body, timeout_ms) -> result."
    @type http_client ::
            (String.t(), [{String.t(), String.t()}], String.t(), pos_integer() ->
               {:ok, non_neg_integer(), binary()} | {:error, Error.t()})

    @type t :: %__MODULE__{
            token: String.t(),
            base_url: String.t(),
            timeout_ms: pos_integer(),
            http_client: http_client()
          }

    @doc """
    Builds a client. Options: `:base_url`, `:timeout_ms` (default 15_000),
    `:http_client` (for tests). Raises `StablecoinHotSubmit.Error` on invalid input.
    """
    @spec new(String.t(), keyword()) :: t()
    def new(token, opts \\ []) when is_binary(token) and is_list(opts) do
      token = String.trim(token)

      base_url =
        opts
        |> Keyword.get(:base_url, @default_base_url)
        |> to_string()
        |> String.trim_trailing("/")

      timeout_ms = Keyword.get(opts, :timeout_ms, 15_000)
      http_client = Keyword.get(opts, :http_client, &http_request/4)

      cond do
        token == "" ->
          raise Error, message: "A stablecoin.hot API token is required.", code: "missing_token"

        not (is_integer(timeout_ms) and timeout_ms > 0) ->
          raise Error, message: "timeout_ms must be a positive integer.", code: "invalid_argument"

        not valid_base_url?(base_url) ->
          raise Error, message: "base_url must be an http(s) URL.", code: "invalid_argument"

        not is_function(http_client, 4) ->
          raise Error,
            message: "http_client must be a 4-arity function.",
            code: "invalid_argument"

        true ->
          %__MODULE__{
            token: token,
            base_url: base_url,
            timeout_ms: timeout_ms,
            http_client: http_client
          }
      end
    end

    @doc "Sends one submission. Never retries."
    @spec submit(t(), map()) :: {:ok, SubmitResult.t()} | {:error, Error.t()}
    def submit(%__MODULE__{} = client, payload) when is_map(payload) do
      with {:ok, body} <- encode_payload(payload),
           {:ok, status, raw} <-
             client.http_client.(url(client), headers(client), body, client.timeout_ms) do
        handle_response(status, raw)
      end
    end

    def submit(%__MODULE__{}, _payload),
      do: {:error, %Error{message: "Submission payload must be a map.", code: "invalid_payload"}}

    defp valid_base_url?(base_url) do
      case URI.parse(base_url) do
        %URI{scheme: scheme, host: host}
        when scheme in ["http", "https"] and is_binary(host) and host != "" ->
          true

        _ ->
          false
      end
    end

    defp url(%__MODULE__{base_url: base_url}), do: base_url <> "/api/v1/submit"

    defp headers(%__MODULE__{token: token}) do
      [
        {"authorization", "Bearer " <> token},
        {"accept", "application/json"},
        {"user-agent", @user_agent}
      ]
    end

    defp encode_payload(payload) do
      case Jason.encode(payload) do
        {:ok, body} ->
          {:ok, body}

        {:error, _} ->
          {:error, %Error{message: "Could not encode payload.", code: "invalid_payload"}}
      end
    end

    defp handle_response(status, raw) when status in 200..299 do
      body = decode(raw)

      case body do
        %{"redirect" => redirect} when is_binary(redirect) and redirect != "" ->
          id = if is_binary(body["submission_id"]), do: body["submission_id"], else: ""
          {:ok, %SubmitResult{redirect: redirect, submission_id: id}}

        _ ->
          {:error,
           %Error{
             message: "Unexpected response from the submit API.",
             status: status,
             code: "invalid_response",
             body: body
           }}
      end
    end

    defp handle_response(status, raw) do
      body = decode(raw)
      error = if is_map(body), do: body["error"]
      code = if is_binary(error) and error != "", do: error, else: "http_#{status}"
      issues = if is_map(body) and is_list(body["issues"]), do: body["issues"], else: []

      {:error,
       %Error{
         message: "Submission failed: #{code}",
         status: status,
         code: code,
         issues: issues,
         body: body
       }}
    end

    defp decode(raw) do
      case Jason.decode(raw) do
        {:ok, value} -> value
        {:error, _} -> nil
      end
    end

    @doc false
    @spec http_request(String.t(), [{String.t(), String.t()}], String.t(), pos_integer()) ::
            {:ok, non_neg_integer(), binary()} | {:error, Error.t()}
    def http_request(url, headers, body, timeout_ms) do
      http_headers =
        Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

      request = {String.to_charlist(url), http_headers, ~c"application/json", body}

      with {:ok, ssl} <- ssl_options() do
        options = [
          timeout: timeout_ms,
          connect_timeout: timeout_ms,
          autoredirect: false,
          ssl: ssl
        ]

        do_request(request, options)
      end
    end

    # OTP 26+ verifies peer certificates and hostnames by default; pass the
    # options explicitly so OTP 25 does too. OTP 24 has no OS trust-store API,
    # and silently skipping verification there would leak the bearer token.
    defp ssl_options do
      if Code.ensure_loaded?(:public_key) and function_exported?(:public_key, :cacerts_get, 0) do
        try do
          {:ok,
           [
             verify: :verify_peer,
             cacerts: :public_key.cacerts_get(),
             customize_hostname_check: [
               match_fun: :public_key.pkix_verify_hostname_match_fun(:https)
             ]
           ]}
        rescue
          e ->
            {:error,
             %Error{
               message: "Could not load the OS CA certificates: #{Exception.message(e)}",
               code: "network_error"
             }}
        end
      else
        {:error,
         %Error{message: "Erlang/OTP 25 or newer is required.", code: "unsupported_runtime"}}
      end
    end

    defp do_request(request, options) do
      case :httpc.request(:post, request, options, body_format: :binary) do
        {:ok, {{_version, status, _reason}, _headers, response_body}} ->
          {:ok, status, IO.iodata_to_binary(response_body)}

        {:error, reason}
        when reason == :timeout or (is_tuple(reason) and elem(reason, 0) == :timeout) ->
          {:error, %Error{message: "Request timed out.", code: "timeout"}}

        {:error, reason} ->
          {:error,
           %Error{
             message: "Could not reach stablecoin.hot: #{inspect(reason)}",
             code: "network_error"
           }}
      end
    end
  end
end
