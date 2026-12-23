using System.Net;
using System.Net.Http.Headers;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;

namespace StablecoinHot.Submit;

public sealed class SubmissionPayload
{
    [JsonPropertyName("name")] public required string Name { get; set; }
    [JsonPropertyName("tagline")] public required string Tagline { get; set; }
    [JsonPropertyName("website")] public required string Website { get; set; }
    [JsonPropertyName("categories")] public required IReadOnlyList<string> Categories { get; set; }
    [JsonPropertyName("contact_email")] public required string ContactEmail { get; set; }
    [JsonPropertyName("chains")] public IReadOnlyList<string>? Chains { get; set; }
    [JsonPropertyName("stablecoins")] public IReadOnlyList<string>? Stablecoins { get; set; }
    [JsonPropertyName("country")] public string? Country { get; set; }
    [JsonPropertyName("geo_focus")] public IReadOnlyList<string>? GeoFocus { get; set; }
    [JsonPropertyName("twitter")] public string? Twitter { get; set; }
    [JsonPropertyName("github")] public string? GitHub { get; set; }
    [JsonPropertyName("docs")] public string? Docs { get; set; }
    [JsonPropertyName("tier_requested")] public string? TierRequested { get; set; }
    [JsonPropertyName("billing_period")] public string? BillingPeriod { get; set; }
    [JsonPropertyName("payment_provider")] public string? PaymentProvider { get; set; }
    [JsonPropertyName("featured_scope_slug")] public string? FeaturedScopeSlug { get; set; }
}

public sealed class SubmitResult
{
    [JsonPropertyName("redirect")] public required string Redirect { get; init; }
    [JsonPropertyName("submission_id")] public string SubmissionId { get; init; } = "";
}

public sealed class StablecoinHotException : Exception
{
    public int StatusCode { get; }
    public string Code { get; }
    public string RawBody { get; }

    public StablecoinHotException(string message, int statusCode, string code, string rawBody)
        : base(message)
    {
        StatusCode = statusCode;
        Code = code;
        RawBody = rawBody;
    }
}

public sealed class SubmitClient : IDisposable
{
    public const string DefaultBaseUrl = "https://stablecoin.hot";
    private static readonly JsonSerializerOptions JsonOptions = new()
    {
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };

    private readonly string _baseUrl;
    private readonly string _token;
    private readonly HttpClient _http;
    private readonly bool _ownsHttp;

    public SubmitClient(string token, string baseUrl = DefaultBaseUrl, TimeSpan? timeout = null, HttpClient? httpClient = null)
    {
        if (string.IsNullOrWhiteSpace(token)) throw new ArgumentException("A stablecoin.hot API token is required.", nameof(token));
        _token = token.Trim();
        _baseUrl = string.IsNullOrWhiteSpace(baseUrl) ? DefaultBaseUrl : baseUrl.TrimEnd('/');
        if (httpClient is not null)
        {
            _http = httpClient;
            _ownsHttp = false;
        }
        else
        {
            _http = new HttpClient { Timeout = timeout ?? TimeSpan.FromSeconds(15) };
            _ownsHttp = true;
        }
    }

    public async Task<SubmitResult> SubmitAsync(SubmissionPayload payload, CancellationToken cancellationToken = default)
    {
        ArgumentNullException.ThrowIfNull(payload);
        using var request = new HttpRequestMessage(HttpMethod.Post, $"{_baseUrl}/api/v1/submit");
        request.Headers.Authorization = new AuthenticationHeaderValue("Bearer", _token);
        request.Headers.TryAddWithoutValidation("User-Agent", "stablecoin-hot-submit-dotnet/0.1.0");
        request.Headers.Accept.Add(new MediaTypeWithQualityHeaderValue("application/json"));
        var json = JsonSerializer.Serialize(payload, JsonOptions);
        request.Content = new StringContent(json, Encoding.UTF8, "application/json");

        HttpResponseMessage response;
        try
        {
            response = await _http.SendAsync(request, cancellationToken).ConfigureAwait(false);
        }
        catch (TaskCanceledException) when (!cancellationToken.IsCancellationRequested)
        {
            throw new StablecoinHotException("Request timed out.", 0, "timeout", "");
        }
        catch (HttpRequestException ex)
        {
            throw new StablecoinHotException($"Could not reach stablecoin.hot: {ex.Message}", 0, "network_error", "");
        }

        using (response)
        {
            var raw = await response.Content.ReadAsStringAsync(cancellationToken).ConfigureAwait(false);
            return ParseResponse((int)response.StatusCode, response.IsSuccessStatusCode, raw);
        }
    }

    private static SubmitResult ParseResponse(int status, bool success, string raw)
    {
        JsonDocument? doc = null;
        try
        {
            if (!string.IsNullOrWhiteSpace(raw)) doc = JsonDocument.Parse(raw);
        }
        catch (JsonException)
        {
            doc = null;
        }

        using (doc)
        {
            if (!success)
            {
                var code = $"http_{status}";
                if (doc is not null && doc.RootElement.ValueKind == JsonValueKind.Object &&
                    doc.RootElement.TryGetProperty("error", out var error) && error.ValueKind == JsonValueKind.String)
                {
                    code = error.GetString() ?? code;
                }
                throw new StablecoinHotException($"Submission failed: {code}", status, code, raw);
            }
            if (doc is null || doc.RootElement.ValueKind != JsonValueKind.Object ||
                !doc.RootElement.TryGetProperty("redirect", out var redirect) || redirect.ValueKind != JsonValueKind.String)
            {
                throw new StablecoinHotException("Unexpected response from the submit API.", status, "invalid_response", raw);
            }
            var id = doc.RootElement.TryGetProperty("submission_id", out var submissionId) && submissionId.ValueKind == JsonValueKind.String
                ? submissionId.GetString() ?? ""
                : "";
            return new SubmitResult { Redirect = redirect.GetString() ?? "", SubmissionId = id };
        }
    }

    public SubmitResult Submit(SubmissionPayload payload) => SubmitAsync(payload).GetAwaiter().GetResult();

    public void Dispose()
    {
        if (_ownsHttp) _http.Dispose();
    }
}
