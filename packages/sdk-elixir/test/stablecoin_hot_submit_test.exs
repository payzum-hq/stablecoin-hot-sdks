defmodule StablecoinHotSubmitTest do
  use ExUnit.Case, async: true

  alias StablecoinHotSubmit.{Client, Error}

  defp stub(status, body), do: fn _url, _headers, _body, _timeout -> {:ok, status, body} end

  test "submits with bearer token and parses result" do
    parent = self()

    stub = fn url, headers, body, _timeout ->
      send(parent, {:request, url, headers, body})
      {:ok, 200, ~s({"redirect":"/directory/submit/thanks/","submission_id":"sub_1"})}
    end

    client = Client.new("sh_dir_test", http_client: stub)

    assert {:ok, result} =
             Client.submit(client, %{
               name: "Acme",
               tagline: "x",
               website: "https://acme.test",
               categories: ["payments"],
               contact_email: "a@acme.test"
             })

    assert result.redirect == "/directory/submit/thanks/"
    assert result.submission_id == "sub_1"

    assert_receive {:request, "https://stablecoin.hot/api/v1/submit", headers, body}
    assert {"authorization", "Bearer sh_dir_test"} in headers
    assert body =~ ~s("name":"Acme")
  end

  test "maps rate limit errors" do
    client = Client.new("sh_dir_test", http_client: stub(429, ~s({"error":"rate_limited"})))

    assert {:error, %Error{status: 429, code: "rate_limited"}} =
             Client.submit(client, %{name: "Acme"})
  end

  test "exposes validation issues" do
    body = ~s({"error":"invalid_payload","issues":[{"path":["website"]}]})
    client = Client.new("sh_dir_test", http_client: stub(400, body))

    assert {:error, %Error{code: "invalid_payload", issues: [_]}} =
             Client.submit(client, %{name: "Acme"})
  end

  test "rejects malformed responses" do
    client = Client.new("t", http_client: stub(200, "<html>"))

    assert {:error, %Error{status: 200, code: "invalid_response"}} =
             Client.submit(client, %{name: "A"})

    client = Client.new("t", http_client: stub(502, ""))
    assert {:error, %Error{status: 502, code: "http_502"}} = Client.submit(client, %{name: "A"})
  end

  test "rejects non-map payloads" do
    client = Client.new("t", http_client: stub(200, "{}"))

    assert {:error, %Error{code: "invalid_payload", status: 0}} =
             Client.submit(client, [:not_a_map])
  end

  test "validates options" do
    assert_raise Error, fn -> Client.new("  ") end
    assert_raise Error, fn -> Client.new("t", timeout_ms: 0) end
    assert_raise Error, fn -> Client.new("t", base_url: "ftp://x") end
  end

  test "maps connection failures from the real httpc transport" do
    client = Client.new("t", base_url: "http://127.0.0.1:1", timeout_ms: 2_000)

    assert {:error, %Error{status: 0, code: "network_error"}} =
             Client.submit(client, %{name: "A"})
  end
end
