module StablecoinHotSubmit

using Downloads
using JSON

export SubmitClient, SubmitResult, StablecoinHotError, submit, new_client

const DEFAULT_BASE_URL = "https://stablecoin.hot"
const USER_AGENT = "stablecoin-hot-submit-julia/0.1.0"

struct SubmitResult
    redirect::String
    submission_id::String
end

"""
    StablecoinHotError

`status` is the HTTP status (0 for network/timeout failures), `code` the API
error code, `issues` the validation issues returned with `invalid_payload`, and
`body` the raw response body (or a diagnostic message for transport failures).
"""
struct StablecoinHotError <: Exception
    status::Int
    code::String
    issues::Vector{Any}
    body::String
end

StablecoinHotError(status::Integer, code::AbstractString, body::AbstractString) =
    StablecoinHotError(Int(status), String(code), Any[], String(body))

Base.showerror(io::IO, e::StablecoinHotError) =
    print(io, "StablecoinHotError(", e.status, ", ", e.code, ")")

"""
    SubmitClient

Holds the API token and connection settings. `transport` is an optional
function `(url, headers, body, timeout) -> (status = Int, content = String)`
used to inject a fake HTTP layer in tests; `nothing` uses `Downloads.request`.
"""
struct SubmitClient
    token::String
    base_url::String
    timeout::Float64
    transport::Union{Nothing,Function}
end

"""
    new_client(token; base_url = "https://stablecoin.hot", timeout = 15, transport = nothing) -> SubmitClient

Create a client for `POST /api/v1/submit`. Tokens are created at
https://stablecoin.hot/developers/.
"""
function new_client(token::AbstractString; base_url::AbstractString = DEFAULT_BASE_URL,
                    timeout::Real = 15, transport::Union{Nothing,Function} = nothing)::SubmitClient
    trimmed = strip(token)
    isempty(trimmed) && throw(StablecoinHotError(0, "missing_token", "A stablecoin.hot API token is required."))
    (isfinite(timeout) && timeout > 0) ||
        throw(StablecoinHotError(0, "invalid_argument", "timeout must be a positive, finite number of seconds."))
    SubmitClient(String(trimmed), String(rstrip(base_url, '/')), Float64(timeout), transport)
end

"""
    submit(client, payload) -> SubmitResult

Send one submission. Never retries; throws `StablecoinHotError` on failure.
"""
function submit(client::SubmitClient, payload::AbstractDict)::SubmitResult
    body = JSON.json(payload)
    url = client.base_url * "/api/v1/submit"
    headers = [
        "Authorization" => "Bearer " * client.token,
        "Content-Type" => "application/json",
        "Accept" => "application/json",
        "User-Agent" => USER_AGENT,
    ]
    transport = client.transport === nothing ? default_transport : client.transport
    response = transport(url, headers, body, client.timeout)
    status = Int(response.status)
    raw = String(response.content)
    decoded = parse_json(raw)
    if status < 200 || status >= 300
        code = string_field(decoded, "error")
        code = code === nothing || isempty(code) ? "http_$(status)" : code
        issues = decoded isa AbstractDict && get(decoded, "issues", nothing) isa AbstractVector ?
            Vector{Any}(decoded["issues"]) : Any[]
        throw(StablecoinHotError(status, code, issues, raw))
    end
    redirect = string_field(decoded, "redirect")
    if redirect === nothing || isempty(redirect)
        throw(StablecoinHotError(status, "invalid_response", raw))
    end
    id = string_field(decoded, "submission_id")
    SubmitResult(redirect, id === nothing ? "" : id)
end

function string_field(decoded, key::String)::Union{Nothing,String}
    decoded isa AbstractDict || return nothing
    value = get(decoded, key, nothing)
    value isa AbstractString ? String(value) : nothing
end

function parse_json(raw::String)
    isempty(raw) && return nothing
    try
        return JSON.parse(raw)
    catch err
        # A non-JSON body (proxy HTML page, truncated response) is reported by
        # the caller as invalid_response / http_<status>; anything else is a bug.
        err isa ErrorException || err isa ArgumentError || rethrow()
        return nothing
    end
end

function default_transport(url::String, headers::Vector{Pair{String,String}}, body::String,
                           timeout::Float64)::NamedTuple{(:status, :content),Tuple{Int,String}}
    output = IOBuffer()
    response = try
        Downloads.request(
            url;
            method = "POST",
            headers = headers,
            input = IOBuffer(body),
            output = output,
            timeout = timeout,
            throw = false,
            verbose = false,
        )
    catch err
        throw(StablecoinHotError(0, "network_error", sprint(showerror, err)))
    end
    if response isa Downloads.RequestError
        code = occursin(r"timed out"i, response.message) ? "timeout" : "network_error"
        throw(StablecoinHotError(0, code, "Could not reach stablecoin.hot: " * response.message))
    end
    return (status = Int(response.status), content = String(take!(output)))
end

end # module
