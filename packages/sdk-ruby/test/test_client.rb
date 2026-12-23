# frozen_string_literal: true

require 'json'
require 'socket'
require 'minitest/autorun'
require_relative '../lib/stablecoin_hot_submit'

# One-shot local HTTP server so the real Net::HTTP transport is exercised.
module LocalServer
  def with_server(response_body, status_line)
    server = TCPServer.new('127.0.0.1', 0)
    request = nil
    thread = Thread.new do
      client = server.accept
      data = +''
      while (line = client.gets)
        data << line
        break if line == "\r\n"
      end
      content_length = data[/content-length:\s*(\d+)/i, 1].to_i
      data << client.read(content_length) if content_length.positive?
      request = data
      client.write("HTTP/1.1 #{status_line}\r\nContent-Type: application/json\r\n" \
                   "Content-Length: #{response_body.bytesize}\r\nConnection: close\r\n\r\n#{response_body}")
      client.close
    end
    yield("http://127.0.0.1:#{server.addr[1]}", lambda {
      thread.join
      request
    })
  ensure
    server&.close
  end
end

class SubmitClientTest < Minitest::Test
  include LocalServer

  def submit_against(body, status_line, payload = { name: 'Acme' })
    with_server(body, status_line) do |base_url, request|
      client = StablecoinHotSubmit::SubmitClient.new('sh_dir_test', base_url: "#{base_url}/")
      begin
        [client.submit(payload), request.call]
      ensure
        request.call # always reap the server thread, even when submit raises
      end
    end
  end

  def test_submits_with_bearer_token
    result, request = submit_against('{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}', '200 OK',
                                     { name: 'Acme', categories: ['payments'], contact_email: 'a@acme.test' })
    assert_equal '/directory/submit/thanks/', result.redirect
    assert_equal 'sub_1', result.submission_id
    assert_match %r{\APOST /api/v1/submit }, request
    assert_includes request, 'Authorization: Bearer sh_dir_test'
    assert_includes request, '"name":"Acme"'
  end

  def test_maps_rate_limit
    err = assert_raises(StablecoinHotSubmit::Error) { submit_against('{"error":"rate_limited"}', '429 Too Many') }
    assert_equal 429, err.status
    assert_equal 'rate_limited', err.code
  end

  def test_exposes_validation_issues
    body = '{"error":"invalid_payload","issues":[{"path":["website"]}]}'
    err = assert_raises(StablecoinHotSubmit::Error) { submit_against(body, '400 Bad Request') }
    assert_equal 'invalid_payload', err.code
    assert_equal 1, err.issues.length
  end

  def test_rejects_malformed_responses
    err = assert_raises(StablecoinHotSubmit::Error) { submit_against('<html>', '200 OK') }
    assert_equal 'invalid_response', err.code
    err = assert_raises(StablecoinHotSubmit::Error) { submit_against('', '502 Bad Gateway') }
    assert_equal 'http_502', err.code
  end

  def test_maps_connection_failures
    client = StablecoinHotSubmit::SubmitClient.new('t', base_url: 'http://127.0.0.1:1', timeout: 2)
    err = assert_raises(StablecoinHotSubmit::Error) { client.submit({ name: 'A' }) }
    assert_equal 0, err.status
    assert_equal 'network_error', err.code
  end

  def test_validates_inputs
    {
      -> { StablecoinHotSubmit::SubmitClient.new('') } => 'missing_token',
      -> { StablecoinHotSubmit::SubmitClient.new(nil) } => 'missing_token',
      -> { StablecoinHotSubmit::SubmitClient.new('t', timeout: 0) } => 'invalid_argument',
      -> { StablecoinHotSubmit::SubmitClient.new('t', timeout: Float::INFINITY) } => 'invalid_argument',
      -> { StablecoinHotSubmit::SubmitClient.new('t', base_url: 'not a url') } => 'invalid_argument',
      -> { StablecoinHotSubmit::SubmitClient.new('t', base_url: 'ftp://x') } => 'invalid_argument',
      -> { StablecoinHotSubmit::SubmitClient.new('t').submit([]) } => 'invalid_payload',
      -> { StablecoinHotSubmit::SubmitClient.new('t').submit({ a: Float::NAN }) } => 'invalid_payload'
    }.each do |call, code|
      assert_equal code, assert_raises(StablecoinHotSubmit::Error, &call).code
    end
  end
end
