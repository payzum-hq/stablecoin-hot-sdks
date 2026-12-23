using System.Net;
using System.Text;
using StablecoinHot.Submit;

var handler = new StubHandler(HttpStatusCode.OK, "{\"redirect\":\"/directory/submit/thanks/\",\"submission_id\":\"sub_1\"}");
using (var client = new SubmitClient("sh_dir_test", "https://stablecoin.hot", null, new HttpClient(handler)))
{
    var result = await client.SubmitAsync(new SubmissionPayload
    {
        Name = "Acme",
        Tagline = "Pay bills with USDC.",
        Website = "https://acme.test",
        Categories = new[] { "payments" },
        ContactEmail = "founder@acme.test",
    });
    if (result.Redirect != "/directory/submit/thanks/" || result.SubmissionId != "sub_1")
        throw new Exception("unexpected result");
    if (handler.Authorization != "Bearer sh_dir_test") throw new Exception($"bad auth: {handler.Authorization}");
    if (handler.Body is null || !handler.Body.Contains("\"name\":\"Acme\"")) throw new Exception("bad body");
}

var limitedHandler = new StubHandler(HttpStatusCode.TooManyRequests, "{\"error\":\"rate_limited\"}");
using (var client = new SubmitClient("sh_dir_test", "https://stablecoin.hot", null, new HttpClient(limitedHandler)))
{
    try
    {
        await client.SubmitAsync(new SubmissionPayload
        {
            Name = "Acme", Tagline = "x", Website = "https://acme.test",
            Categories = new[] { "payments" }, ContactEmail = "a@acme.test",
        });
        throw new Exception("expected error");
    }
    catch (StablecoinHotException ex) when (ex.StatusCode == 429 && ex.Code == "rate_limited")
    {
    }
}

Console.WriteLine("dotnet sdk tests passed");

sealed class StubHandler : HttpMessageHandler
{
    public string? Authorization { get; private set; }
    public string? Body { get; private set; }
    private readonly HttpStatusCode _status;
    private readonly string _response;

    public StubHandler(HttpStatusCode status, string response)
    {
        _status = status;
        _response = response;
    }

    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken cancellationToken)
    {
        Authorization = request.Headers.Authorization?.ToString();
        Body = request.Content is null ? null : await request.Content.ReadAsStringAsync(cancellationToken);
        return new HttpResponseMessage(_status)
        {
            Content = new StringContent(_response, Encoding.UTF8, "application/json"),
        };
    }
}
