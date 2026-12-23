using Sockets
using Test
using StablecoinHotSubmit

const SUCCESS_BODY = "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}"

stub(status, content) = (url, headers, body, timeout) -> (status = status, content = content)

# One-shot HTTP/1.1 server so the real Downloads-based transport is exercised.
function serve_once(status::Int, body::String)
    server = listen(Sockets.localhost, 0)
    port = Int(getsockname(server)[2])
    request = Channel{String}(1)
    @async begin
        sock = accept(server)
        head = IOBuffer()
        content_length = 0
        while true
            line = readline(sock; keep = true)
            write(head, line)
            m = match(r"^content-length:\s*(\d+)"i, line)
            m === nothing || (content_length = parse(Int, m.captures[1]))
            line == "\r\n" && break
        end
        payload = String(read(sock, content_length))
        put!(request, String(take!(head)) * payload)
        write(sock, "HTTP/1.1 $(status) X\r\nContent-Type: application/json\r\n" *
                    "Content-Length: $(sizeof(body))\r\nConnection: close\r\n\r\n$(body)")
        close(sock)
        close(server)
    end
    return "http://127.0.0.1:$(port)", request
end

@testset "StablecoinHotSubmit" begin
    @testset "submits with bearer token" begin
        seen = Ref{Any}(nothing)
        client = new_client("sh_dir_test", transport = (url, headers, body, timeout) -> begin
            seen[] = (url = url, headers = headers, body = body, timeout = timeout)
            (status = 200, content = SUCCESS_BODY)
        end)
        result = submit(client, Dict(
            "name" => "Acme",
            "tagline" => "Pay bills with USDC.",
            "website" => "https://acme.test",
            "categories" => ["payments"],
            "contact_email" => "a@acme.test",
        ))
        @test result.redirect == "/directory/submit/thanks/"
        @test result.submission_id == "sub_1"
        @test seen[].url == "https://stablecoin.hot/api/v1/submit"
        @test ("Authorization" => "Bearer sh_dir_test") in seen[].headers
        @test occursin("\"name\":\"Acme\"", seen[].body)
    end

    @testset "maps rate limit errors" begin
        err = try
            submit(new_client("sh_dir_test", transport = stub(429, "{\"error\":\"rate_limited\"}")), Dict("name" => "Acme"))
            nothing
        catch e
            e
        end
        @test err isa StablecoinHotError
        @test err.status == 429
        @test err.code == "rate_limited"
    end

    @testset "exposes validation issues" begin
        body = "{\"error\":\"invalid_payload\",\"issues\":[{\"path\":[\"website\"]}]}"
        err = try
            submit(new_client("sh_dir_test", transport = stub(400, body)), Dict("name" => "Acme"))
            nothing
        catch e
            e
        end
        @test err isa StablecoinHotError
        @test err.code == "invalid_payload"
        @test length(err.issues) == 1
    end

    @testset "rejects malformed success bodies" begin
        @test_throws StablecoinHotError submit(new_client("t", transport = stub(200, "<html>")), Dict("name" => "A"))
        @test_throws StablecoinHotError submit(new_client("t", transport = stub(502, "")), Dict("name" => "A"))
    end

    @testset "validates options" begin
        @test_throws StablecoinHotError new_client("  ")
        @test_throws StablecoinHotError new_client("t", timeout = 0)
        @test_throws StablecoinHotError new_client("t", timeout = Inf)
    end

    @testset "default transport against a real socket" begin
        base, request = serve_once(200, SUCCESS_BODY)
        result = submit(new_client("sh_dir_test", base_url = base * "/", timeout = 5), Dict("name" => "Acme"))
        @test result.submission_id == "sub_1"
        raw = take!(request)
        @test startswith(raw, "POST /api/v1/submit ")
        @test occursin(r"authorization: Bearer sh_dir_test"i, raw)
        @test endswith(raw, "{\"name\":\"Acme\"}")

        base, _ = serve_once(429, "{\"error\":\"rate_limited\"}")
        err = try
            submit(new_client("sh_dir_test", base_url = base, timeout = 5), Dict("name" => "Acme"))
            nothing
        catch e
            e
        end
        @test err isa StablecoinHotError && err.status == 429 && err.code == "rate_limited"
    end

    @testset "network errors are mapped" begin
        err = try
            submit(new_client("t", base_url = "http://127.0.0.1:1", timeout = 5), Dict("name" => "A"))
            nothing
        catch e
            e
        end
        @test err isa StablecoinHotError
        @test err.status == 0
        @test err.code == "network_error"
    end
end
