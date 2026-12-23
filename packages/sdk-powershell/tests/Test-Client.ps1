using module ../StablecoinHotSubmit/StablecoinHotSubmit.psd1

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { throw "assertion failed: $Message" }
}

function Get-SdkError([scriptblock]$Action) {
    try { & $Action | Out-Null }
    catch [StablecoinHotException] { return $_.Exception }
    return $null
}

function Get-StubTransport([int]$Status, [string]$Content) {
    # Transport arguments (url, token, body, timeout) are ignored by this stub.
    return { [pscustomobject]@{ status = $Status; content = $Content } }.GetNewClosure()
}

$acme = @{
    name = 'Acme'; tagline = 'Pay bills with USDC.'; website = 'https://acme.test';
    categories = @('payments'); contact_email = 'a@acme.test'
}

# Success with an injected transport.
$script:seen = $null
$client = New-StablecoinHotClient -Token ' sh_dir_test ' -Transport {
    param($url, $token, $body, $timeout)
    $script:seen = [pscustomobject]@{ url = $url; token = $token; body = $body; timeout = $timeout }
    [pscustomobject]@{ status = 200; content = '{"redirect":"/directory/submit/thanks/","submission_id":"sub_1"}' }
}
$result = Submit-StablecoinHotListing -Client $client -Payload $acme
Assert ($result.Redirect -eq '/directory/submit/thanks/') 'redirect'
Assert ($result.SubmissionId -eq 'sub_1') 'submission id'
Assert ($script:seen.url -eq 'https://stablecoin.hot/api/v1/submit') 'url'
Assert ($script:seen.token -eq 'sh_dir_test') 'token trimmed'
Assert ($script:seen.body -match '"name":"Acme"') 'body'
Assert ($script:seen.body -match '"categories":\["payments"\]') 'array kept as array'
Assert (-not "$client".Contains('sh_dir_test')) 'token hidden from ToString'

# API error mapping.
$limited = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -Transport (Get-StubTransport 429 '{"error":"rate_limited"}')) -Payload $acme }
Assert ($null -ne $limited -and $limited.Status -eq 429 -and $limited.Code -eq 'rate_limited') 'rate limit mapped'

$invalid = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -Transport (Get-StubTransport 400 '{"error":"invalid_payload","issues":[{"path":"name"}]}')) -Payload $acme }
Assert ($invalid.Code -eq 'invalid_payload' -and $invalid.Issues.Count -eq 1) 'issues mapped'

$html = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -Transport (Get-StubTransport 502 '<html>')) -Payload $acme }
Assert ($html.Code -eq 'http_502') 'non-JSON error body'

$empty = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -Transport (Get-StubTransport 200 '')) -Payload $acme }
Assert ($empty.Code -eq 'invalid_response') 'empty 2xx'

$throwing = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -Transport { throw 'boom' }) -Payload $acme }
Assert ($throwing.Code -eq 'network_error' -and $throwing.Status -eq 0) 'transport exception mapped'

# Default HttpClient transport against local sockets.
$probe = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$probe.Start()
$closedPort = $probe.LocalEndpoint.Port
$probe.Stop()
$refused = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -BaseUrl "http://127.0.0.1:$closedPort") -Payload $acme }
Assert ($refused.Code -eq 'network_error' -and $refused.Status -eq 0) 'connection refused mapped'

$silent = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Loopback, 0)
$silent.Start()
try {
    $slow = Get-SdkError { Submit-StablecoinHotListing -Client (New-StablecoinHotClient -Token 't' -BaseUrl "http://127.0.0.1:$($silent.LocalEndpoint.Port)" -TimeoutSeconds 1) -Payload $acme }
}
finally { $silent.Stop() }
Assert ($slow.Code -eq 'timeout') 'timeout mapped'

# Argument validation.
Assert ((Get-SdkError { New-StablecoinHotClient -Token '  ' }).Code -eq 'missing_token') 'missing token'
Assert ((Get-SdkError { New-StablecoinHotClient -Token 't' -BaseUrl 'ftp://x' }).Code -eq 'invalid_argument') 'bad scheme'
Assert ((Get-SdkError { New-StablecoinHotClient -Token 't' -BaseUrl 'not a url' }).Code -eq 'invalid_argument') 'bad url'

Write-Output 'powershell sdk tests passed'
