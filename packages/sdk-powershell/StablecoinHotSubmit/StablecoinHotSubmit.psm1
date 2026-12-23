# stablecoin.hot submit SDK for PowerShell.
# Homepage: https://stablecoin.hot
# Source: https://gitlab008.coinradar.co/saas-landing-pages/stablecoin.hot

Set-StrictMode -Version Latest

# Status is the HTTP status (0 for network/timeout failures), Code the API error
# code, Issues the validation issues sent with invalid_payload, RawBody the raw
# response body.
class StablecoinHotException : System.Exception {
    [int]$Status
    [string]$Code
    [object[]]$Issues
    [string]$RawBody

    StablecoinHotException([string]$message, [int]$status, [string]$code, [string]$rawBody, [object[]]$issues) : base($message) {
        $this.Status = $status
        $this.Code = $code
        $this.RawBody = $rawBody
        $this.Issues = $issues
    }

    StablecoinHotException([string]$message, [int]$status, [string]$code, [string]$rawBody) : base($message) {
        $this.Status = $status
        $this.Code = $code
        $this.RawBody = $rawBody
        $this.Issues = @()
    }
}

class SubmitResult {
    [string]$Redirect
    [string]$SubmissionId

    SubmitResult([string]$redirect, [string]$submissionId) {
        $this.Redirect = $redirect
        $this.SubmissionId = $submissionId
    }
}

class StablecoinHotClient {
    [string]$Token
    [string]$BaseUrl
    [int]$TimeoutSeconds
    [scriptblock]$Transport

    StablecoinHotClient([string]$token, [string]$baseUrl, [int]$timeoutSeconds, [scriptblock]$transport) {
        $this.Token = $token
        $this.BaseUrl = $baseUrl
        $this.TimeoutSeconds = $timeoutSeconds
        $this.Transport = $transport
    }

    # Keeps the bearer token out of transcripts and Format-* output.
    [string] ToString() {
        return "StablecoinHotClient($($this.BaseUrl))"
    }
}

function New-StablecoinHotClient {
    <#
    .SYNOPSIS
    Creates a client for POST https://stablecoin.hot/api/v1/submit.
    .DESCRIPTION
    Tokens are created at https://stablecoin.hot/developers/. -Transport is an
    optional scriptblock (url, token, body, timeoutSeconds) returning an object
    with status/content, used to inject a fake HTTP layer in tests.
    #>
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSUseShouldProcessForStateChangingFunctions', '',
        Justification = 'Only builds an in-memory client object; no system state changes.')]
    [CmdletBinding()]
    [OutputType([StablecoinHotClient])]
    param(
        [Parameter(Mandatory = $true)][AllowEmptyString()][string]$Token,
        [ValidateNotNullOrEmpty()][string]$BaseUrl = 'https://stablecoin.hot',
        [ValidateRange(1, 300)][int]$TimeoutSeconds = 15,
        [scriptblock]$Transport
    )

    $trimmed = $Token.Trim()
    if ($trimmed.Length -eq 0) {
        throw [StablecoinHotException]::new('A stablecoin.hot API token is required.', 0, 'missing_token', '')
    }
    $normalized = $BaseUrl.Trim().TrimEnd('/')
    $parsed = $null
    if (-not [System.Uri]::TryCreate($normalized, [System.UriKind]::Absolute, [ref]$parsed) -or
        $parsed.Scheme -notin @('http', 'https') -or $parsed.Host.Length -eq 0) {
        throw [StablecoinHotException]::new('BaseUrl must be an absolute http:// or https:// URL.', 0, 'invalid_argument', '')
    }

    return [StablecoinHotClient]::new($trimmed, $normalized, $TimeoutSeconds, $Transport)
}

function Invoke-StablecoinHotRequest {
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory = $true)][StablecoinHotClient]$Client,
        [Parameter(Mandatory = $true)][string]$Url,
        [Parameter(Mandatory = $true)][string]$Body
    )
    if ($null -ne $Client.Transport) {
        try {
            return & $Client.Transport $Url $Client.Token $Body $Client.TimeoutSeconds
        }
        catch [StablecoinHotException] {
            throw
        }
        catch {
            throw [StablecoinHotException]::new("Could not reach stablecoin.hot: $($_.Exception.Message)", 0, 'network_error', '')
        }
    }

    # A POST must not be silently replayed as GET; 3xx surfaces as http_3xx.
    $handler = [System.Net.Http.HttpClientHandler]::new()
    $handler.AllowAutoRedirect = $false
    $http = [System.Net.Http.HttpClient]::new($handler, $true)
    $http.Timeout = [TimeSpan]::FromSeconds($Client.TimeoutSeconds)
    try {
        $request = [System.Net.Http.HttpRequestMessage]::new([System.Net.Http.HttpMethod]::Post, $Url)
        $request.Headers.Authorization = [System.Net.Http.Headers.AuthenticationHeaderValue]::new('Bearer', $Client.Token)
        $request.Headers.Accept.ParseAdd('application/json')
        $request.Headers.UserAgent.ParseAdd('stablecoin-hot-submit-powershell/0.1.0')
        $request.Content = [System.Net.Http.StringContent]::new($Body, [System.Text.Encoding]::UTF8, 'application/json')
        $response = $http.SendAsync($request).GetAwaiter().GetResult()
        $raw = $response.Content.ReadAsStringAsync().GetAwaiter().GetResult()
        return [pscustomobject]@{ status = [int]$response.StatusCode; content = $raw }
    }
    catch [System.Threading.Tasks.TaskCanceledException] {
        throw [StablecoinHotException]::new('Request timed out.', 0, 'timeout', '')
    }
    catch [System.Net.Http.HttpRequestException], [System.IO.IOException] {
        throw [StablecoinHotException]::new("Could not reach stablecoin.hot: $($_.Exception.Message)", 0, 'network_error', '')
    }
    finally {
        $http.Dispose()
    }
}

function ConvertFrom-StablecoinHotJson {
    [OutputType([hashtable])]
    param([string]$Raw)
    if ($null -eq $Raw -or $Raw.Trim().Length -eq 0) {
        return $null
    }
    try {
        $decoded = $Raw | ConvertFrom-Json -AsHashtable -Depth 10 -ErrorAction Stop
    }
    catch [System.ArgumentException], [System.Management.Automation.RuntimeException] {
        # Non-JSON bodies (proxy HTML pages, truncated responses) are reported by
        # the caller as http_<status> or invalid_response.
        return $null
    }
    if ($decoded -is [hashtable]) { return $decoded }
    return $null
}

function Get-StablecoinHotString {
    [OutputType([string])]
    param([hashtable]$Decoded, [string]$Key)
    if ($null -ne $Decoded -and $Decoded.ContainsKey($Key) -and $Decoded[$Key] -is [string]) {
        return $Decoded[$Key]
    }
    return ''
}

function Submit-StablecoinHotListing {
    <#
    .SYNOPSIS
    Sends one submission to POST /api/v1/submit.
    .DESCRIPTION
    Never retries. Throws StablecoinHotException (Status, Code, Issues, RawBody)
    on failure; returns a SubmitResult (Redirect, SubmissionId) on success.
    #>
    [CmdletBinding()]
    [OutputType([SubmitResult])]
    param(
        [Parameter(Mandatory = $true)][StablecoinHotClient]$Client,
        [Parameter(Mandatory = $true)][System.Collections.IDictionary]$Payload
    )

    try {
        $body = ConvertTo-Json -InputObject $Payload -Depth 10 -Compress -ErrorAction Stop
    }
    catch {
        throw [StablecoinHotException]::new("Could not encode payload: $($_.Exception.Message)", 0, 'invalid_payload', '')
    }
    $response = Invoke-StablecoinHotRequest -Client $Client -Url "$($Client.BaseUrl)/api/v1/submit" -Body $body
    if ($null -eq $response -or $null -eq $response.PSObject.Properties['status'] -or $null -eq $response.PSObject.Properties['content']) {
        throw [StablecoinHotException]::new('Transport returned no status/content.', 0, 'invalid_response', '')
    }
    $status = [int]$response.status
    $raw = [string]$response.content
    $decoded = ConvertFrom-StablecoinHotJson -Raw $raw

    if ($status -lt 200 -or $status -ge 300) {
        $code = Get-StablecoinHotString -Decoded $decoded -Key 'error'
        if ($code.Length -eq 0) { $code = "http_$status" }
        $issues = @()
        if ($null -ne $decoded -and $decoded.ContainsKey('issues') -and $decoded['issues'] -is [System.Collections.IList]) {
            $issues = @($decoded['issues'])
        }
        throw [StablecoinHotException]::new("Submission failed: $code", $status, $code, $raw, $issues)
    }

    $redirect = Get-StablecoinHotString -Decoded $decoded -Key 'redirect'
    if ($redirect.Length -eq 0) {
        throw [StablecoinHotException]::new('Unexpected response from the submit API.', $status, 'invalid_response', $raw)
    }
    return [SubmitResult]::new($redirect, (Get-StablecoinHotString -Decoded $decoded -Key 'submission_id'))
}

Export-ModuleMember -Function New-StablecoinHotClient, Submit-StablecoinHotListing
