-- Lua SDK for submitting listings to https://stablecoin.hot with an API token.
-- Homepage: https://stablecoin.hot
-- Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

local socket = require("socket")
local http = require("socket.http")
local ltn12 = require("ltn12")
local cjson = require("cjson.safe")

local M = {}

M.VERSION = "0.1.0"
M.DEFAULT_BASE_URL = "https://stablecoin.hot"

local USER_AGENT = "stablecoin-hot-submit-lua/" .. M.VERSION
local CA_FILES = {
  "/etc/ssl/certs/ca-certificates.crt", -- Debian / Ubuntu / Alpine
  "/etc/pki/tls/certs/ca-bundle.crt", -- Fedora / RHEL
  "/etc/ssl/cert.pem", -- macOS / BSD / Alpine
  "/etc/ssl/ca-bundle.pem", -- openSUSE
}

local Client = {}
Client.__index = Client

local function trim(value)
  return (tostring(value):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function new_error(status, code, message, extra)
  local err = { status = status or 0, code = code, message = message, issues = {} }
  for k, v in pairs(extra or {}) do
    err[k] = v
  end
  return err
end

local function find_ca_file()
  for _, path in ipairs(CA_FILES) do
    local f = io.open(path, "r")
    if f then
      f:close()
      return path
    end
  end
  return nil
end

-- RFC 6125 matching: a wildcard covers exactly one left-most label.
local function hostname_matches(pattern, host)
  pattern, host = pattern:lower(), host:lower()
  if pattern == host then
    return true
  end
  local suffix = pattern:match("^%*(%..+)$")
  if not suffix then
    return false
  end
  local first_label, rest = host:match("^([^.]+)(%..+)$")
  return first_label ~= nil and rest == suffix
end

local function certificate_names(cert)
  local names = {}
  local ext = cert:extensions() or {}
  local san = ext["2.5.29.17"]
  for _, name in ipairs((san and san.dNSName) or {}) do
    names[#names + 1] = name
  end
  if #names == 0 then
    for _, entry in ipairs(cert:subject() or {}) do
      if entry.name == "commonName" or entry.name == "CN" then
        names[#names + 1] = entry.value
      end
    end
  end
  return names
end

local function verify_hostname(conn, host)
  local cert = conn:getpeercertificate()
  if not cert then
    return nil, "TLS peer sent no certificate"
  end
  for _, name in ipairs(certificate_names(cert)) do
    if hostname_matches(name, host) then
      return true
    end
  end
  return nil, "TLS certificate does not match host " .. host
end

local function tls_wrap(sock, host, timeout)
  local ok_ssl, ssl = pcall(require, "ssl")
  if not ok_ssl then
    return nil, "LuaSec (luasec) is required for https URLs"
  end
  local cafile = find_ca_file()
  if not cafile then
    return nil, "no system CA bundle found for TLS verification"
  end
  local conn, err = ssl.wrap(sock, {
    mode = "client",
    protocol = "any",
    options = { "all", "no_sslv2", "no_sslv3", "no_tlsv1", "no_tlsv1_1" },
    verify = { "peer", "fail_if_no_peer_cert" },
    cafile = cafile,
  })
  if not conn then
    return nil, err
  end
  conn:sni(host)
  conn:settimeout(timeout)
  local handshake_ok, handshake_err = conn:dohandshake()
  if not handshake_ok then
    return nil, "TLS handshake failed: " .. tostring(handshake_err)
  end
  local verified, verify_err = verify_hostname(conn, host)
  if not verified then
    return nil, verify_err
  end
  return conn
end

-- LuaSocket connection factory. It pins the per-request timeout (LuaSocket
-- otherwise applies its module-global http.TIMEOUT) and, for https, performs
-- certificate + hostname verification that LuaSec's ssl.https skips by default.
local function make_create(scheme, timeout)
  return function()
    local raw, err = socket.tcp()
    if not raw then
      return nil, err
    end
    local conn = { sock = raw }
    local function forward(name)
      return function(self, ...)
        return self.sock[name](self.sock, ...)
      end
    end
    for _, name in ipairs({ "send", "receive", "close", "getfd", "dirty", "setoption" }) do
      conn[name] = forward(name)
    end
    function conn.settimeout(self)
      return self.sock:settimeout(timeout)
    end
    function conn.connect(self, host, port)
      self.sock:settimeout(timeout)
      local ok, connect_err = self.sock:connect(host, port)
      if not ok then
        return nil, connect_err
      end
      if scheme == "https" then
        local tls, tls_err = tls_wrap(self.sock, host, timeout)
        if not tls then
          self.sock:close()
          return nil, tls_err
        end
        self.sock = tls
      end
      return 1
    end
    return conn
  end
end

local function default_transport(url, headers, body, timeout)
  local scheme = url:match("^(%a[%w+.-]*)://")
  local chunks = {}
  local ok, status = http.request({
    url = url,
    method = "POST",
    headers = headers,
    source = ltn12.source.string(body),
    sink = ltn12.sink.table(chunks),
    create = make_create(scheme, timeout),
    redirect = false,
  })
  if not ok then
    return nil, status
  end
  return tonumber(status), table.concat(chunks)
end

function M.new(token, opts)
  opts = opts or {}
  if token == nil or trim(token) == "" then
    return nil, new_error(0, "missing_token", "A stablecoin.hot API token is required.")
  end
  local timeout = opts.timeout or 15
  if type(timeout) ~= "number" or timeout ~= timeout or timeout <= 0 or timeout == math.huge then
    return nil, new_error(0, "invalid_argument", "timeout must be a positive, finite number of seconds.")
  end
  local base_url = tostring(opts.base_url or M.DEFAULT_BASE_URL):gsub("/+$", "")
  if not base_url:match("^https?://[^/]+") then
    return nil, new_error(0, "invalid_argument", "base_url must be an http(s) URL.")
  end
  if opts.transport ~= nil and type(opts.transport) ~= "function" then
    return nil, new_error(0, "invalid_argument", "transport must be a function.")
  end
  return setmetatable({
    token = trim(token),
    base_url = base_url,
    timeout = timeout,
    transport = opts.transport,
  }, Client)
end

local function parse_response(status, raw)
  local decoded = nil
  if type(raw) == "string" and #raw > 0 then
    decoded = cjson.decode(raw)
  end
  local body = type(decoded) == "table" and decoded or nil
  if status < 200 or status >= 300 then
    local code = (body and type(body.error) == "string" and body.error ~= "") and body.error
      or ("http_" .. tostring(status))
    local issues = (body and type(body.issues) == "table") and body.issues or {}
    return nil, new_error(status, code, "Submission failed: " .. code, { issues = issues, body = decoded })
  end
  if not body or type(body.redirect) ~= "string" or body.redirect == "" then
    return nil, new_error(status, "invalid_response", "Unexpected response from the submit API.", { body = decoded })
  end
  return {
    redirect = body.redirect,
    submission_id = type(body.submission_id) == "string" and body.submission_id or "",
  }
end

-- Sends one submission. Returns result or nil, err. Never retries.
function Client:submit(payload)
  if type(payload) ~= "table" then
    return nil, new_error(0, "invalid_payload", "Submission payload must be a table.")
  end
  local body = cjson.encode(payload)
  if body == nil then
    return nil, new_error(0, "invalid_payload", "Could not encode payload.")
  end
  local headers = {
    ["Authorization"] = "Bearer " .. self.token,
    ["Content-Type"] = "application/json",
    ["Accept"] = "application/json",
    ["User-Agent"] = USER_AGENT,
    ["Content-Length"] = tostring(#body),
  }
  local transport = self.transport or default_transport
  local status, raw = transport(self.base_url .. "/api/v1/submit", headers, body, self.timeout)
  if type(status) ~= "number" then
    local reason = tostring(raw)
    local code = reason:find("timeout", 1, true) and "timeout" or "network_error"
    return nil, new_error(0, code, "Could not reach stablecoin.hot: " .. reason)
  end
  return parse_response(status, raw)
end

M.Client = Client
M._hostname_matches = hostname_matches

return M
