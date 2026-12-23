# frozen_string_literal: true

require 'json'
require 'net/http'
require 'openssl'
require 'uri'
require 'timeout'
require_relative 'stablecoin_hot_submit/version'

# Client for POST https://stablecoin.hot/api/v1/submit. Tokens are created at
# https://stablecoin.hot/developers/.
module StablecoinHotSubmit
  DEFAULT_BASE_URL = 'https://stablecoin.hot'
  USER_AGENT = "stablecoin-hot-submit-ruby/#{VERSION}".freeze

  # Raised for every failure. +status+ is 0 for network/timeout errors.
  class Error < StandardError
    attr_reader :status, :code, :issues, :body

    def initialize(message, status: 0, code: 'request_failed', issues: [], body: nil)
      super(message)
      @status = status
      @code = code
      @issues = issues
      @body = body
    end
  end

  SubmitResult = Struct.new(:redirect, :submission_id, keyword_init: true)

  # Sends submissions with a bearer token. Never retries.
  class SubmitClient
    attr_reader :base_url, :timeout

    def initialize(token, base_url: DEFAULT_BASE_URL, timeout: 15)
      @token = token.to_s.strip
      raise Error.new('A stablecoin.hot API token is required.', code: 'missing_token') if @token.empty?
      unless timeout.is_a?(Numeric) && timeout.positive? && timeout.finite?
        raise Error.new('timeout must be a positive, finite number of seconds.', code: 'invalid_argument')
      end

      @base_url = base_url.to_s.sub(%r{/+\z}, '')
      @endpoint = parse_endpoint(@base_url)
      @timeout = timeout
    end

    def submit(payload)
      raise Error.new('Submission payload must be a Hash.', code: 'invalid_payload') unless payload.is_a?(Hash)

      parse_response(perform(build_request(encode(payload))))
    end

    private

    def parse_endpoint(base_url)
      uri = URI.parse("#{base_url}/api/v1/submit")
      return uri if uri.is_a?(URI::HTTP) && !uri.host.to_s.empty?

      raise Error.new('base_url must be an http(s) URL.', code: 'invalid_argument')
    rescue URI::InvalidURIError
      raise Error.new('base_url must be an http(s) URL.', code: 'invalid_argument')
    end

    def encode(payload)
      JSON.generate(payload)
    rescue JSON::GeneratorError, Encoding::UndefinedConversionError => e
      raise Error.new("Could not encode payload: #{e.message}", code: 'invalid_payload')
    end

    def build_request(body)
      request = Net::HTTP::Post.new(@endpoint)
      request['Authorization'] = "Bearer #{@token}"
      request['Content-Type'] = 'application/json'
      request['Accept'] = 'application/json'
      request['User-Agent'] = USER_AGENT
      request.body = body
      request
    end

    def perform(request)
      Net::HTTP.start(@endpoint.host, @endpoint.port,
                      use_ssl: @endpoint.scheme == 'https',
                      verify_mode: OpenSSL::SSL::VERIFY_PEER,
                      open_timeout: @timeout, read_timeout: @timeout, write_timeout: @timeout) do |http|
        http.request(request)
      end
    rescue Timeout::Error
      # Net::OpenTimeout / ReadTimeout / WriteTimeout all inherit from Timeout::Error.
      raise Error.new('Request timed out.', code: 'timeout')
    rescue SocketError, SystemCallError, IOError, OpenSSL::SSL::SSLError => e
      raise Error.new("Could not reach stablecoin.hot: #{e.message}", code: 'network_error')
    end

    def parse_response(response)
      body = parse_json(response.body)
      status = response.code.to_i
      raise_http_error(status, body) unless response.is_a?(Net::HTTPSuccess)

      redirect = string_field(body, 'redirect')
      if redirect.nil?
        raise Error.new('Unexpected response from the submit API.',
                        status: status, code: 'invalid_response', body: body)
      end

      SubmitResult.new(redirect: redirect, submission_id: string_field(body, 'submission_id') || '')
    end

    def raise_http_error(status, body)
      error_code = string_field(body, 'error') || "http_#{status}"
      issues = body.is_a?(Hash) && body['issues'].is_a?(Array) ? body['issues'] : []
      raise Error.new("Submission failed: #{error_code}", status: status, code: error_code, issues: issues, body: body)
    end

    def string_field(body, key)
      value = body.is_a?(Hash) ? body[key] : nil
      value.is_a?(String) && !value.empty? ? value : nil
    end

    def parse_json(raw)
      return nil if raw.nil? || raw.empty?

      JSON.parse(raw)
    rescue JSON::ParserError
      nil
    end
  end
end
