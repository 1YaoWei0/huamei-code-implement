#requires -Version 7.4

<#
.SYNOPSIS
    Generic D365 recurring-integration runner — part of the d365-recurring-integrations skill library.

.DESCRIPTION
    Loads configuration from a saved profile JSON, applies any parameter overrides,
    recomputes all derived values at runtime, then executes the specified endpoint type.

    Supported endpoint types:
      recurring-import-enqueue   POST /api/connector/enqueue  (requires -PayloadFile)
      recurring-export-dequeue   GET  /api/connector/dequeue  (optional -AutoAck to immediately acknowledge)
      acknowledgment             POST /api/connector/ack      (requires -AckBodyFile = a prior dequeue response body)
      message-status             POST /data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetMessageStatus            (requires -MessageId)
      execution-id-lookup        POST /data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionIdByMessageId   (requires -MessageId)
      execution-errors           POST /data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionErrors          (requires -ExecutionId)

    Captures: status code, timing, response headers (Authorization redacted), body.
    Body-diffs each run against the most recent prior run for the same profile.
    Run results are partitioned by profileId so diffs are never cross-profile.

.PARAMETER EnvironmentPath
    Path to an environment JSON saved by the d365-recurring-integrations skill.
    Supplies baseUrl, tenantId, clientId, encryptedSecretFile, and outputRoot.
    If omitted and the profile contains an environmentId, the script auto-derives the path as
    references/environments/<environmentId>.json relative to the profile file location.
    For backward compatibility, v1/v2 profiles with inline fields can still supply non-secret auth values.

.PARAMETER ProfilePath
    Path to a profile JSON saved by the d365-recurring-integrations skill (schema v3 recommended).
    Supplies endpointType, activityId, entityName, and environmentId.
    Schema v1/v2 profiles with inline auth fields are accepted with a warning.

.PARAMETER EndpointType
    Endpoint to call. Overrides profile.endpointType.
    Accepted: recurring-import-enqueue, recurring-export-dequeue, acknowledgment, message-status, execution-id-lookup, execution-errors

.PARAMETER MessageId
    Message ID (GUID) returned by a successful enqueue call.
    Required for message-status and execution-id-lookup.
    Always supplied at runtime — never stored in the profile.

.PARAMETER ExecutionId
    Data project execution ID. Required for execution-errors.
    Obtain it from a prior execution-id-lookup run. Always supplied at runtime — never stored.

.PARAMETER AckBodyFile
    Path to a file containing the exact body returned by a prior /dequeue call.
    Required for the standalone acknowledgment endpoint. The bytes are POSTed verbatim to /ack.

.PARAMETER AutoAck
    For recurring-export-dequeue: immediately acknowledge the dequeued message by POSTing the
    captured dequeue response body back to /ack in the same run. No-op when the queue is empty.

.PARAMETER BaseUrl
    D365 environment base URL. Use this to run the same profile against a different environment.

.PARAMETER TenantId
    Microsoft Entra ID tenant ID. Overrides profile.tenantId.

.PARAMETER ClientId
    App registration client ID. Overrides profile.clientId.

.PARAMETER EncryptedSecretFile
    Path to a GPG symmetrically-encrypted secret file (AES256, created with `gpg --symmetric`).
    Overrides profile.encryptedSecretFile. If omitted, falls back to the default file
    %USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg if it exists. There is no environment-variable
    override for this path.

    This script never invokes gpg, handles the passphrase, or writes the secret to disk. A
    separate "holder" process (Set-D365ClientSecret.ps1), started by the user in their own
    interactive shell, decrypts the secret into its own memory and serves it over a local named
    pipe (ACL-restricted to the current Windows user). This script only ever connects to that pipe
    as a client to read the secret for one request at a time.

.PARAMETER ActivityId
    Recurring data project activity GUID (with or without curly braces). Overrides profile.activityId.

.PARAMETER EntityName
    Data entity name for the enqueue query string. Overrides profile.entityName.

.PARAMETER PayloadFile
    File to POST as the import payload. Overrides profile.defaultPayloadFile.

.PARAMETER OutputRoot
    Root folder for run results. Partitioned by profileId inside this root.
    Defaults to profile.outputRoot, then %USERPROFILE%\Desktop\enqueue-runs.

.PARAMETER PollIntervalSeconds
    For message-status: seconds between rechecks when status is non-terminal.
    Default: 0 (no polling — run once and report).

.PARAMETER PollMaxAttempts
    For message-status: maximum poll attempts before giving up. Default: 12.

.EXAMPLE
    # Run with environment + profile (standard daily use)
    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-dev.json' `
        -ProfilePath     '.\references\prior-runs\contoso-dev\enqueue-<activityId>.json' `
        -PayloadFile     'C:\files\MyImportPayload.txt'

.EXAMPLE
    # Check message status with polling
    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-dev.json' `
        -ProfilePath     '.\references\prior-runs\contoso-dev\message-status.json' `
        -MessageId       '<message-guid-from-enqueue-response>' `
        -PollIntervalSeconds 10 -PollMaxAttempts 12

.EXAMPLE
    # Run the same profile against a different environment
    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-test.json' `
        -ProfilePath     '.\references\prior-runs\contoso-dev\enqueue-<activityId>.json' `
        -PayloadFile     'C:\files\MyImportPayload.txt'

.EXAMPLE
    # Outbound export: dequeue, download the file, then acknowledge in one cycle
    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-dev.json' `
        -EndpointType    'recurring-export-dequeue' `
        -ActivityId      '<export-activity-guid>' `
        -AutoAck

.EXAMPLE
    # Look up the execution ID for an enqueued message, then list its errors
    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-dev.json' `
        -EndpointType    'execution-id-lookup' `
        -MessageId       '<message-guid-from-enqueue-response>'

    & '.\scripts\Invoke-D365RecurringIntegration.ps1' `
        -EnvironmentPath '.\references\environments\contoso-dev.json' `
        -EndpointType    'execution-errors' `
        -ExecutionId     '<execution-id>'
#>

[CmdletBinding()]
param (
    [string] $EnvironmentPath,
    [string] $ProfilePath,
    [string] $EndpointType,
    [string] $BaseUrl,
    [string] $TenantId,
    [string] $ClientId,
    [string] $EncryptedSecretFile,
    [string] $ActivityId,
    [string] $EntityName,
    [string] $PayloadFile,
    [string] $MessageId,
    [string] $ExecutionId,
    [string] $AckBodyFile,
    [switch] $AutoAck,
    [string] $OutputRoot,
    [int]    $PollIntervalSeconds = 0,
    [int]    $PollMaxAttempts     = 12
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# ── Load profile ──────────────────────────────────────────────────────────────
$p = $null
if ($ProfilePath) {
    if (-not (Test-Path $ProfilePath)) { throw "Profile not found: $ProfilePath" }
    $p = Get-Content $ProfilePath -Raw | ConvertFrom-Json
    $schemaVer = if ($p.PSObject.Properties['schemaVersion']) { [int]$p.schemaVersion } else { 1 }
    if ($schemaVer -lt 3) {
        Write-Warning "Profile is schema v$schemaVer (pre-environment refactor). Inline fields will be used as fallback when available; upgrade to v3 when convenient."
    }
}

# ── Auto-derive EnvironmentPath from profile's environmentId if not supplied ──
if (-not $EnvironmentPath -and $p -and $p.PSObject.Properties['environmentId'] -and $p.environmentId) {
    $profileDir      = Split-Path (Resolve-Path $ProfilePath) -Parent
    $derivedEnvPath  = Join-Path $profileDir "..\..\environments\$($p.environmentId).json"
    $derivedEnvPath  = [System.IO.Path]::GetFullPath($derivedEnvPath)
    if (Test-Path $derivedEnvPath) {
        $EnvironmentPath = $derivedEnvPath
        Write-Verbose "Auto-resolved environment file: $EnvironmentPath"
    }
}

# ── Load environment file ─────────────────────────────────────────────────────
$e = $null
if ($EnvironmentPath) {
    if (-not (Test-Path $EnvironmentPath)) { throw "Environment file not found: $EnvironmentPath" }
    $e = Get-Content $EnvironmentPath -Raw | ConvertFrom-Json
}

# ── Resolve effective values: explicit param > environment file > profile (fallback) > default ──
function Get-PVal ([string]$Key) {
    # Check environment file first (auth + connection fields)
    if ($null -ne $e) {
        $prop = $e.PSObject.Properties[$Key]
        if ($prop -and ($null -ne $prop.Value) -and "$($prop.Value)" -ne '') { return "$($prop.Value)" }
    }
    # Fall back to profile (supports v1/v2 inline auth for backward compat)
    if ($null -ne $p) {
        $prop = $p.PSObject.Properties[$Key]
        if ($prop -and ($null -ne $prop.Value) -and "$($prop.Value)" -ne '') { return "$($prop.Value)" }
    }
    return $null
}

function Get-ProfileVal ([string]$Key) {
    if ($null -eq $p) { return $null }
    $prop = $p.PSObject.Properties[$Key]
    if ($prop -and ($null -ne $prop.Value) -and "$($prop.Value)" -ne '') { return "$($prop.Value)" }
    return $null
}

function Resolve ([string]$ParamVal, [string]$Key, [string]$Default = '') {
    if ($ParamVal -and $ParamVal -ne '') { return $ParamVal }
    $v = Get-PVal $Key
    if ($v) { return $v }
    return $Default
}

function Resolve-EncryptedSecretFilePath {
    param([hashtable] $Eff)

    $path = if ($Eff.EncryptedSecretFile) { "$($Eff.EncryptedSecretFile)".Trim() } else { '' }
    if ([string]::IsNullOrWhiteSpace($path)) { return $null }
    return $path
}

function Get-DefaultEncryptedSecretFilePath {
    return "$([Environment]::GetFolderPath('UserProfile'))\.d365fo\D365_CLIENT_SECRET.gpg"
}

# This script never invokes gpg, handles the passphrase, or writes the secret to disk. A separate
# "holder" process (Set-D365ClientSecret.ps1), started by the user (or their agent, in a new
# visible window) in its own interactive shell, decrypts the secret into ITS memory and serves it
# over a local named pipe restricted by ACL to the current Windows user. This script is only ever
# a pipe CLIENT — it connects, reads the secret for this one request, and disconnects.

# Derives the named pipe a holder serves on from a hash of the encrypted file's FULL path (not just
# its leaf name), so two environments whose encrypted files share a filename — e.g. separate folders
# each holding D365_CLIENT_SECRET.gpg — never map to the same pipe and read each other's secret.
# MUST match Get-SecretPipeName in Set-D365ClientSecret.ps1 exactly, or the runner will never find a
# holder that a user has started for a given encrypted file.
function Get-SecretPipeName {
    param([string] $EncryptedFilePath)

    $normalized = [Environment]::ExpandEnvironmentVariables($EncryptedFilePath)
    try { $normalized = [System.IO.Path]::GetFullPath($normalized) } catch { }
    $normalized = $normalized.TrimEnd('\', '/').ToLowerInvariant()

    $hashBytes = [System.Security.Cryptography.SHA256]::HashData([System.Text.Encoding]::UTF8.GetBytes($normalized))
    $hash = [System.BitConverter]::ToString($hashBytes, 0, 8).Replace('-', '')

    $leaf = [System.IO.Path]::GetFileNameWithoutExtension($EncryptedFilePath)
    if ([string]::IsNullOrWhiteSpace($leaf)) { $leaf = 'secret' }
    return "D365Secret_${leaf}_$hash"
}

function Get-ClientSecretFromPipe {
    param([string] $PipeName, [int] $ConnectTimeoutMs = 1500)

    $client = $null
    try {
        $client = [System.IO.Pipes.NamedPipeClientStream]::new('.', $PipeName, [System.IO.Pipes.PipeDirection]::InOut)
        $client.Connect($ConnectTimeoutMs)
        $reader = [System.IO.StreamReader]::new($client)
        $secret = $reader.ReadToEnd()
        if ([string]::IsNullOrWhiteSpace($secret)) { return $null }
        return $secret
    } catch {
        return $null
    } finally {
        if ($client) { $client.Dispose() }
    }
}

function Get-ClientSecret {
    param([hashtable] $Eff)

    $encryptedFilePath = Resolve-EncryptedSecretFilePath -Eff $Eff
    if (-not $encryptedFilePath) { $encryptedFilePath = Get-DefaultEncryptedSecretFilePath }

    $pipeName = Get-SecretPipeName -EncryptedFilePath $encryptedFilePath
    $secret = Get-ClientSecretFromPipe -PipeName $pipeName
    if ($secret) { return $secret }

    # No holder is currently serving this encrypted file's secret. Point at the one script that
    # does both create (if needed) and hold — it must run in its OWN interactive shell (a new,
    # separate, visible window is fine; this runner never touches gpg, the passphrase, or the
    # decrypted secret's origin directly).
    $holderScript = Join-Path $PSScriptRoot 'Set-D365ClientSecret.ps1'
    $spawnCommand = "Start-Process pwsh -ArgumentList '-NoLogo','-NoProfile','-File','$holderScript','-EncryptedSecretFile','$encryptedFilePath' -WindowStyle Normal -PassThru"
    throw "No secret holder is running for '$encryptedFilePath' (pipe '$pipeName' not reachable). In your own PowerShell window (or have your agent run this to open a new one), run:`n`n    $spawnCommand`n`nThen re-run this script. The holder stays alive until its window is closed or it times out from inactivity."
}

# ── Shared bearer-token helper (used by export/ack/execution endpoints) ──────────
# NOTE: enqueue and message-status keep their own inline token blocks (locked); do not refactor them.
function Get-BearerToken {
    param([hashtable] $Eff)
    $clientSecret = Get-ClientSecret -Eff $Eff
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $resp = Invoke-RestMethod -Uri $Eff.TokenUrl -Method POST -Body @{
            grant_type    = 'client_credentials'
            client_id     = $Eff.ClientId
            client_secret = $clientSecret
            scope         = $Eff.Scope
        }
    } finally {
        $sw.Stop()
        Remove-Variable clientSecret -ErrorAction SilentlyContinue
    }
    $expiresIn = if ($resp.PSObject.Properties['expires_in']) { $resp.expires_in } else { '?' }
    return [PSCustomObject]@{ Token = $resp.access_token; ElapsedMs = $sw.ElapsedMilliseconds; ExpiresIn = $expiresIn }
}

# ── Resilient /ack POST helper ───────────────────────────────────────────────
# D365's /ack binds the request body to an ActivityMessage object. On load-balanced
# environments the POST body occasionally fails to reach the bound parameter (the server
# returns HTTP 400 {"Message":"ActivityMessage was not specified in the body."}). That is a
# binding failure that happens BEFORE the PopReceipt is validated, so the message is NOT
# consumed and the same request can be retried safely with the identical body. This helper
# transparently retries that specific transient failure.
function Invoke-AckPost {
    param(
        [string]  $Uri,
        [string]  $Token,
        [byte[]]  $BodyBytes,
        [string]  $ContentType = 'application/json',
        [int]     $MaxAttempts = 4,
        [int]     $RetryDelayMs = 750
    )
    $attempt = 0
    while ($true) {
        $attempt++
        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $resp = Invoke-WebRequest -Uri $Uri -Method POST `
                        -Headers @{ Authorization = "Bearer $Token" } `
                        -ContentType $ContentType -Body $BodyBytes -UseBasicParsing
            $sw.Stop()
            return [PSCustomObject]@{
                StatusCode = [int]$resp.StatusCode; Body = $resp.Content; Headers = $resp.Headers
                Error = $null; DurationMs = $sw.ElapsedMilliseconds; Attempts = $attempt
            }
        } catch {
            $sw.Stop()
            $sc  = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
            $bd  = $_.ErrorDetails.Message
            $err = $_.Exception.Message
            $transient = ($sc -eq 400 -and $bd -and ($bd -match 'ActivityMessage was not specified in the body'))
            if ($transient -and $attempt -lt $MaxAttempts) {
                Write-Log "Ack attempt $attempt got transient empty-body 400; retrying in $($RetryDelayMs)ms…" 'Yellow'
                Start-Sleep -Milliseconds $RetryDelayMs
                continue
            }
            return [PSCustomObject]@{
                StatusCode = $sc; Body = $bd; Headers = @{}
                Error = $err; DurationMs = $sw.ElapsedMilliseconds; Attempts = $attempt
            }
        }
    }
}

$eff = @{
    EndpointType = (Resolve $EndpointType 'endpointType' 'recurring-import-enqueue')
    BaseUrl      = (Resolve $BaseUrl      'baseUrl')
    TenantId     = (Resolve $TenantId     'tenantId')
    ClientId     = (Resolve $ClientId     'clientId')
    EncryptedSecretFile = (Resolve $EncryptedSecretFile 'encryptedSecretFile')
    ActivityId   = (Resolve $ActivityId   'activityId')
    EntityName   = (Resolve $EntityName   'entityName')
    PayloadFile  = (Resolve $PayloadFile  'defaultPayloadFile')
    MessageId    = if ($MessageId -and $MessageId -ne '') { $MessageId } else { $null }
    ExecutionId  = if ($ExecutionId -and $ExecutionId -ne '') { $ExecutionId } else { $null }
    AckBodyFile  = if ($AckBodyFile -and $AckBodyFile -ne '') { $AckBodyFile } else { $null }
    AutoAck      = [bool]$AutoAck
    OutputRoot   = (Resolve $OutputRoot   'outputRoot' '%USERPROFILE%\Desktop\enqueue-runs')
    ProfileId    = (Get-ProfileVal 'profileId')
    Label        = (Get-ProfileVal 'label')
}

# Expand environment variable tokens (e.g. %USERPROFILE%) in path fields
foreach ($key in @('EncryptedSecretFile', 'PayloadFile', 'AckBodyFile', 'OutputRoot')) {
    if ($eff[$key]) { $eff[$key] = [Environment]::ExpandEnvironmentVariables($eff[$key]) }
}

# Strip curly braces from ActivityId if present (D365 APIs don't want them in the URL)
if ($eff.ActivityId) { $eff.ActivityId = $eff.ActivityId.Trim('{', '}') }

# ── Recompute all derived values at runtime (never trust stored derived values) ──
$eff.Scope     = "$($eff.BaseUrl)/.default"
$eff.TokenUrl  = "https://login.microsoftonline.com/$($eff.TenantId)/oauth2/v2.0/token"
$eff.StatusUrl = "$($eff.BaseUrl)/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetMessageStatus"
$eff.ExecIdUrl     = "$($eff.BaseUrl)/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionIdByMessageId"
$eff.ExecErrorsUrl = "$($eff.BaseUrl)/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionErrors"
if ($eff.ActivityId) {
    $eff.DequeueUrl = "$($eff.BaseUrl)/api/connector/dequeue/$([Uri]::EscapeDataString($eff.ActivityId))"
    $eff.AckUrl     = "$($eff.BaseUrl)/api/connector/ack/$([Uri]::EscapeDataString($eff.ActivityId))"
}
if ($eff.ActivityId -and $eff.EntityName) {
    $eff.EnqueueUrl = "$($eff.BaseUrl)/api/connector/enqueue/$([Uri]::EscapeDataString($eff.ActivityId))?entity=$([Uri]::EscapeDataString($eff.EntityName))"
}

# ── Validate required fields ──────────────────────────────────────────────────
$missing = [System.Collections.Generic.List[string]]::new()
if (-not $eff.BaseUrl)    { $missing.Add('BaseUrl') }
if (-not $eff.TenantId)   { $missing.Add('TenantId') }
if (-not $eff.ClientId)   { $missing.Add('ClientId') }
if ($eff.EndpointType -eq 'recurring-import-enqueue') {
    if (-not $eff.ActivityId)  { $missing.Add('ActivityId') }
    if (-not $eff.EntityName)  { $missing.Add('EntityName') }
    if (-not $eff.PayloadFile) { $missing.Add('PayloadFile (use -PayloadFile or set defaultPayloadFile in profile)') }
}
if ($eff.EndpointType -eq 'message-status') {
    if (-not $eff.MessageId) { $missing.Add('MessageId (-MessageId <guid-from-enqueue-response>)') }
}
if ($eff.EndpointType -in @('recurring-export-dequeue', 'acknowledgment')) {
    if (-not $eff.ActivityId) { $missing.Add('ActivityId') }
}
if ($eff.EndpointType -eq 'acknowledgment') {
    if (-not $eff.AckBodyFile) { $missing.Add('AckBodyFile (-AckBodyFile <path-to-prior-dequeue-response-body>)') }
}
if ($eff.EndpointType -eq 'execution-id-lookup') {
    if (-not $eff.MessageId) { $missing.Add('MessageId (-MessageId <guid-from-enqueue-response>)') }
}
if ($eff.EndpointType -eq 'execution-errors') {
    if (-not $eff.ExecutionId) { $missing.Add('ExecutionId (-ExecutionId <id-from-execution-id-lookup>)') }
}
if ($missing.Count -gt 0) { throw "Missing required values: $($missing -join '; ')" }
if ($eff.PayloadFile -and -not (Test-Path $eff.PayloadFile)) { throw "Payload file not found: $($eff.PayloadFile)" }
if ($eff.AckBodyFile -and -not (Test-Path $eff.AckBodyFile)) { throw "Ack body file not found: $($eff.AckBodyFile)" }

# Ensure encrypted secret source is available up front so configuration errors fail fast.
$validatedSecret = Get-ClientSecret -Eff $eff
Remove-Variable validatedSecret -ErrorAction SilentlyContinue

# ── Endpoint type guard ───────────────────────────────────────────────────────
$supported = @('recurring-import-enqueue', 'recurring-export-dequeue', 'acknowledgment', 'message-status', 'execution-id-lookup', 'execution-errors')
if ($eff.EndpointType -notin $supported) {
    throw "Endpoint type '$($eff.EndpointType)' is not yet implemented. Supported: $($supported -join ', ')."
}

# ── Run folder (partitioned by profileId so diffs are always profile-scoped) ──
$partition = if ($eff.ProfileId)    { $eff.ProfileId }
             elseif ($eff.ActivityId) { "activityId-$($eff.ActivityId)" }
             else                   { "$($eff.EndpointType)-$(([Uri]$eff.BaseUrl).Host.Split('.')[0])" }
$RunId     = Get-Date -Format 'yyyyMMdd_HHmmss'
$RunFolder = Join-Path $eff.OutputRoot "$partition\$RunId"
New-Item -ItemType Directory -Path $RunFolder -Force | Out-Null

function Write-Log {
    param([string]$Message, [string]$Color = 'Gray')
    $ts = Get-Date -Format 'HH:mm:ss.fff'
    Write-Host "[$ts] $Message" -ForegroundColor $Color
    Add-Content -Path (Join-Path $RunFolder 'run.log') -Value "[$ts] $Message"
}

Write-Log "Run ID        : $RunId"
Write-Log "Profile       : $(if ($eff.Label) { $eff.Label } elseif ($eff.ProfileId) { $eff.ProfileId } else { '(no profile)' })"
Write-Log "Endpoint type : $($eff.EndpointType)"
if ($eff.EndpointType -eq 'recurring-import-enqueue') {
    Write-Log "Payload       : $($eff.PayloadFile) ($([Math]::Round((Get-Item $eff.PayloadFile).Length / 1KB, 2)) KB)"
    Write-Log "Enqueue URL   : $($eff.EnqueueUrl)"
}
if ($eff.EndpointType -eq 'message-status') {
    Write-Log "Message ID    : $($eff.MessageId)"
    Write-Log "Status URL    : $($eff.StatusUrl)"
}
if ($eff.EndpointType -eq 'recurring-export-dequeue') {
    Write-Log "Activity ID   : $($eff.ActivityId)"
    Write-Log "Dequeue URL   : $($eff.DequeueUrl)"
    Write-Log "Auto-ack      : $(if ($eff.AutoAck) { 'Yes' } else { 'No' })"
}
if ($eff.EndpointType -eq 'acknowledgment') {
    Write-Log "Activity ID   : $($eff.ActivityId)"
    Write-Log "Ack URL       : $($eff.AckUrl)"
    Write-Log "Ack body file : $($eff.AckBodyFile)"
}
if ($eff.EndpointType -eq 'execution-id-lookup') {
    Write-Log "Message ID    : $($eff.MessageId)"
    Write-Log "Lookup URL    : $($eff.ExecIdUrl)"
}
if ($eff.EndpointType -eq 'execution-errors') {
    Write-Log "Execution ID  : $($eff.ExecutionId)"
    Write-Log "Errors URL    : $($eff.ExecErrorsUrl)"
}

# ── recurring-import-enqueue ──────────────────────────────────────────────────
if ($eff.EndpointType -eq 'recurring-import-enqueue') {

    # Obtain bearer token
    Write-Log 'Requesting bearer token…'
    $clientSecret = Get-ClientSecret -Eff $eff
    $tokenSw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $tokenResponse = Invoke-RestMethod -Uri $eff.TokenUrl -Method POST -Body @{
            grant_type    = 'client_credentials'
            client_id     = $eff.ClientId
            client_secret = $clientSecret
            scope         = $eff.Scope
        }
    } catch {
        Write-Log "Token request FAILED: $($_.Exception.Message)" 'Red'
        throw
    } finally {
        $tokenSw.Stop()
        Remove-Variable clientSecret -ErrorAction SilentlyContinue
    }
    $accessToken = $tokenResponse.access_token
    Write-Log "Token obtained in $($tokenSw.ElapsedMilliseconds) ms (expires_in=$($tokenResponse.expires_in)s)" 'Green'

    # POST payload
    $reqHeaders   = @{ Authorization = "Bearer $accessToken"; 'Content-Type' = 'application/octet-stream' }
    $payloadBytes = [System.IO.File]::ReadAllBytes($eff.PayloadFile)

    Write-Log 'Sending POST…'
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $response   = Invoke-WebRequest -Uri $eff.EnqueueUrl -Method POST `
                          -Headers $reqHeaders -Body $payloadBytes -UseBasicParsing
        $sw.Stop()
        $statusCode = [int]$response.StatusCode
        $body       = $response.Content
        $rawHeaders = $response.Headers
        $errText    = $null
    } catch {
        $sw.Stop()
        $statusCode = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
        $body       = $_.ErrorDetails.Message
        $rawHeaders = @{}
        $errText    = $_.Exception.Message
    } finally {
        Remove-Variable accessToken -ErrorAction SilentlyContinue
    }

    $durationMs = $sw.ElapsedMilliseconds
    $pass       = ($statusCode -ge 200 -and $statusCode -lt 300)

    # Flatten and redact response headers (never log Authorization or bearer tokens)
    $headersFlat = @{}
    foreach ($key in $rawHeaders.Keys) {
        if ($key -iin @('Authorization', 'x-ms-token')) { $headersFlat[$key] = '[REDACTED]'; continue }
        $headersFlat[$key] = $rawHeaders[$key] -join ', '
    }

    # Save run result
    [ordered]@{
        runId        = $RunId
        timestamp    = (Get-Date -Format 'o')
        profileId    = $eff.ProfileId
        label        = $eff.Label
        environment  = $eff.BaseUrl
        endpointType = $eff.EndpointType
        entityName   = $eff.EntityName
        activityId   = $eff.ActivityId
        enqueueUrl   = $eff.EnqueueUrl
        payloadFile  = $eff.PayloadFile
        statusCode   = $statusCode
        durationMs   = $durationMs
        pass         = $pass
        error        = $errText
        headers      = $headersFlat
        body         = $body
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $RunFolder 'result.json') -Encoding UTF8
    $body | Set-Content (Join-Path $RunFolder 'response_body.txt') -Encoding UTF8

    # Console summary
    Write-Host ''
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    Write-Host '  RUN SUMMARY' -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    [PSCustomObject]@{
        Environment     = $eff.BaseUrl
        Entity          = $eff.EntityName
        Status          = $statusCode
        'Duration (ms)' = $durationMs
        Pass            = if ($pass) { '✓' } else { '✗' }
        Notes           = if ($errText) { $errText }
                          elseif ($body -and $body.Length -gt 100) { $body.Substring(0, 100) + '…' }
                          else { $body }
    } | Format-Table -AutoSize

    if ($pass) { Write-Log "Succeeded (HTTP $statusCode, $($durationMs)ms)" 'Green' }
    else       { Write-Log "FAILED (HTTP $statusCode, $($durationMs)ms) – $errText" 'Red'; if ($body) { Write-Log "Body: $body" 'Yellow' } }
    Write-Host "Results saved to: $RunFolder" -ForegroundColor Cyan

    # Body diff vs most recent prior run for this same profile
    $partitionDir = Join-Path $eff.OutputRoot $partition
    $prevRun = Get-ChildItem $partitionDir -Directory -ErrorAction SilentlyContinue |
        Sort-Object Name -Descending |
        Where-Object { $_.Name -ne $RunId } |
        Select-Object -First 1

    if ($prevRun) {
        $prevBodyPath = Join-Path $prevRun.FullName 'response_body.txt'
        if (Test-Path $prevBodyPath) {
            $prevBody = Get-Content $prevBodyPath -Raw
            Write-Host ''
            Write-Host "── Body diff vs run $($prevRun.Name) ──────────────────" -ForegroundColor Cyan
            if ($prevBody -eq $body) {
                Write-Host '  Identical to previous run.' -ForegroundColor Green
            } else {
                Write-Host '  Response body CHANGED since previous run:' -ForegroundColor Yellow
                $diff = Compare-Object ($prevBody -split "`n") ($body -split "`n")
                foreach ($line in $diff) {
                    $color = if ($line.SideIndicator -eq '=>') { 'Green' } else { 'Red' }
                    Write-Host "  $($line.SideIndicator) $($line.InputObject)" -ForegroundColor $color
                }
            }
        }
    }
}

# ── message-status ────────────────────────────────────────────────────────────
if ($eff.EndpointType -eq 'message-status') {

    # Known status values and their meanings
    $statusMeaning = @{
        'Enqueued'            = 'File successfully enqueued to blob storage'
        'Dequeued'            = 'File successfully dequeued from blob storage'
        'Acked'               = 'Exported file acknowledged as downloaded'
        'Preprocessing'       = 'Import/export operation is preprocessing'
        'Processing'          = 'Import/export operation is in process'
        'Processed'           = 'Completed successfully'
        'PreProcessingError'  = 'Failed in preprocessing stage'
        'ProcessedWithErrors' = 'Completed with errors'
        'PostProcessingFailed'= 'Failed during post-processing'
    }
    $terminalSuccess = @('Processed')
    $terminalFailure = @('PreProcessingError', 'ProcessedWithErrors', 'PostProcessingFailed')

    # Obtain bearer token once; reuse across all poll attempts
    Write-Log 'Requesting bearer token…'
    $clientSecret = Get-ClientSecret -Eff $eff
    $tokenSw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $tokenResponse = Invoke-RestMethod -Uri $eff.TokenUrl -Method POST -Body @{
            grant_type    = 'client_credentials'
            client_id     = $eff.ClientId
            client_secret = $clientSecret
            scope         = $eff.Scope
        }
    } catch {
        Write-Log "Token request FAILED: $($_.Exception.Message)" 'Red'
        throw
    } finally {
        $tokenSw.Stop()
        Remove-Variable clientSecret -ErrorAction SilentlyContinue
    }
    $accessToken = $tokenResponse.access_token
    Write-Log "Token obtained in $($tokenSw.ElapsedMilliseconds) ms (expires_in=$($tokenResponse.expires_in)s)" 'Green'

    $reqHeaders  = @{ Authorization = "Bearer $accessToken"; 'Content-Type' = 'application/json' }
    $requestBody = "{`"messageId`":`"$($eff.MessageId)`"}"

    $attempt       = 0
    $terminalState = $false
    $allResults    = [System.Collections.Generic.List[object]]::new()

    do {
        $attempt++
        if ($attempt -gt 1) {
            Write-Log "Polling — attempt $attempt of $PollMaxAttempts (waiting ${PollIntervalSeconds}s)…" 'Cyan'
            Start-Sleep -Seconds $PollIntervalSeconds
        }

        $sw = [System.Diagnostics.Stopwatch]::StartNew()
        try {
            $response   = Invoke-WebRequest -Uri $eff.StatusUrl -Method POST `
                              -Headers $reqHeaders -Body $requestBody -UseBasicParsing
            $sw.Stop()
            $httpStatus = [int]$response.StatusCode
            $rawBody    = $response.Content
            $errText    = $null
        } catch {
            $sw.Stop()
            $httpStatus = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
            $rawBody    = $_.ErrorDetails.Message
            $errText    = $_.Exception.Message
        }

        $durationMs = $sw.ElapsedMilliseconds

        # D365 returns the status as a quoted JSON string e.g. "Processed" — strip the quotes
        $importStatus  = ($rawBody -replace '^"' -replace '"$').Trim()
        $meaning       = if ($statusMeaning.ContainsKey($importStatus)) { $statusMeaning[$importStatus] } else { '(unknown status)' }
        $isSuccess     = $importStatus -in $terminalSuccess
        $isFailure     = $importStatus -in $terminalFailure
        $terminalState = $isSuccess -or $isFailure
        $httpPass      = ($httpStatus -ge 200 -and $httpStatus -lt 300)
        $statusIcon    = if ($isSuccess) { '✓' } elseif ($isFailure) { '✗' } else { '…' }

        $allResults.Add([ordered]@{
            runId        = $RunId
            attempt      = $attempt
            timestamp    = (Get-Date -Format 'o')
            profileId    = $eff.ProfileId
            label        = $eff.Label
            environment  = $eff.BaseUrl
            endpointType = $eff.EndpointType
            messageId    = $eff.MessageId
            httpStatus   = $httpStatus
            importStatus = $importStatus
            meaning      = $meaning
            terminal     = $terminalState
            pass         = ($httpPass -and $isSuccess)
            durationMs   = $durationMs
            error        = $errText
        })

        $logColor = if ($isSuccess) { 'Green' } elseif ($isFailure) { 'Red' } else { 'Yellow' }
        Write-Log "$statusIcon  Import status: $importStatus — $meaning  (HTTP $httpStatus, $($durationMs)ms)" $logColor

    } while (-not $terminalState -and $PollIntervalSeconds -gt 0 -and $attempt -lt $PollMaxAttempts)

    if (-not $terminalState -and $PollIntervalSeconds -gt 0 -and $attempt -ge $PollMaxAttempts) {
        Write-Log "Poll limit reached ($PollMaxAttempts attempts). Last status: $importStatus" 'Yellow'
    }

    Remove-Variable accessToken -ErrorAction SilentlyContinue
    $allResults | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $RunFolder 'result.json') -Encoding UTF8
    $importStatus  | Set-Content (Join-Path $RunFolder 'response_body.txt') -Encoding UTF8

    # Console summary
    Write-Host ''
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    Write-Host '  MESSAGE STATUS SUMMARY' -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    [PSCustomObject]@{
        Environment     = $eff.BaseUrl
        MessageId       = $eff.MessageId
        'Import Status' = $importStatus
        Meaning         = $meaning
        Terminal        = if ($terminalState) { 'Yes' } else { 'No (still in progress)' }
        Attempts        = $attempt
        Pass            = $statusIcon
    } | Format-Table -AutoSize
    Write-Host "Results saved to: $RunFolder" -ForegroundColor Cyan
}

# ── recurring-export-dequeue (+ optional auto-ack) ────────────────────────────
if ($eff.EndpointType -eq 'recurring-export-dequeue') {

    Write-Log 'Requesting bearer token…'
    $tok         = Get-BearerToken $eff
    $accessToken = $tok.Token
    Write-Log "Token obtained in $($tok.ElapsedMs) ms (expires_in=$($tok.ExpiresIn)s)" 'Green'

    $reqHeaders  = @{ Authorization = "Bearer $accessToken" }
    $dequeueFile = Join-Path $RunFolder 'dequeue_response.bin'

    Write-Log "Sending GET dequeue… ($($eff.DequeueUrl))"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $response   = Invoke-WebRequest -Uri $eff.DequeueUrl -Method GET `
                          -Headers $reqHeaders -OutFile $dequeueFile -PassThru -UseBasicParsing
        $sw.Stop()
        $statusCode = [int]$response.StatusCode
        $rawHeaders = $response.Headers
        $errText    = $null
    } catch {
        $sw.Stop()
        $statusCode = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
        $rawHeaders = @{}
        $errText    = $_.Exception.Message
        if ($_.ErrorDetails.Message) { Set-Content -Path $dequeueFile -Value $_.ErrorDetails.Message -Encoding UTF8 }
    }
    $durationMs = $sw.ElapsedMilliseconds

    # Inspect the dequeued payload
    $payloadBytes = if (Test-Path $dequeueFile) { [System.IO.File]::ReadAllBytes($dequeueFile) } else { [byte[]]@() }
    $payloadLen   = $payloadBytes.Count
    $isZip        = ($payloadLen -ge 4 -and $payloadBytes[0] -eq 0x50 -and $payloadBytes[1] -eq 0x4B -and
                     $payloadBytes[2] -eq 0x03 -and $payloadBytes[3] -eq 0x04)
    $textPreview  = if (-not $isZip -and $payloadLen -gt 0) { [System.Text.Encoding]::UTF8.GetString($payloadBytes) } else { '' }
    $contentType  = if ($rawHeaders -and $rawHeaders['Content-Type']) { ($rawHeaders['Content-Type'] -join ', ') } else { 'application/octet-stream' }
    $httpPass     = ($statusCode -ge 200 -and $statusCode -lt 300)

    # Newer D365 dequeue returns a JSON envelope describing the message, not the raw package:
    #   { CorrelationId, PopReceipt, DownloadLocation, IsDownLoadFileExist, FileDownLoadErrorMessage, LastDequeueDateTime }
    # Older/onebox behavior returns the raw data package (ZIP) directly.
    $envelope        = $null
    $downloadUrl     = $null
    $isEnvelope      = $false
    if (-not $isZip -and $textPreview) {
        try { $envelope = $textPreview | ConvertFrom-Json -ErrorAction Stop } catch { $envelope = $null }
        if ($envelope -and $envelope.PSObject.Properties['IsDownLoadFileExist']) { $isEnvelope = $true }
    }

    if ($isEnvelope) {
        $fileExists  = [bool]$envelope.IsDownLoadFileExist
        $downloadUrl = if ($envelope.PSObject.Properties['DownloadLocation']) { $envelope.DownloadLocation } else { $null }
        $hasData     = $httpPass -and $fileExists
    } else {
        # No envelope: a real package (ZIP) means data; a short body that STARTS WITH a "no X"
        # phrase means an empty queue. Anchoring avoids misclassifying a real file that merely
        # happens to contain those words somewhere in its content.
        $trimmedPreview = $textPreview.Trim()
        $looksNoData = (-not $isZip) -and ($payloadLen -eq 0 -or
                       ($payloadLen -lt 256 -and $trimmedPreview -match '(?i)^"?\s*no\s+(file|message|data|content|blob)'))
        $hasData     = $httpPass -and ($payloadLen -gt 0) -and (-not $looksNoData)
    }

    # Human-readable preview saved next to the raw bytes
    $previewText  = if ($isZip) { "[binary data package — $payloadLen bytes — ZIP/PK header]" }
                    elseif ($payloadLen -eq 0) { '[empty response body]' }
                    else { $textPreview }
    $previewText | Set-Content (Join-Path $RunFolder 'response_body.txt') -Encoding UTF8

    if ($httpPass) {
        if ($isEnvelope -and $hasData)      { Write-Log "Dequeued message descriptor in $($durationMs)ms (file available for download)" 'Green' }
        elseif ($isEnvelope -and -not $hasData) { Write-Log "Dequeue returned no message (queue empty) in $($durationMs)ms" 'Yellow' }
        elseif ($hasData)                   { Write-Log "Dequeued $payloadLen bytes ($(if ($isZip) {'data package'} else {'file'})) in $($durationMs)ms" 'Green' }
        else                                { Write-Log "Dequeue returned no message (queue empty) in $($durationMs)ms" 'Yellow' }
    } else {
        Write-Log "Dequeue FAILED (HTTP $statusCode, $($durationMs)ms) – $errText" 'Red'
    }

    # ── Download the actual export file when the envelope advertises one (read-only) ──
    # Only attach the D365 bearer token when DownloadLocation is on the SAME host as the base URL
    # (the AOS connector download endpoint). Azure blob SAS URLs are self-authorizing and live on a
    # different host — sending the bearer token there would leak it, so download those without auth.
    $downloadFile = $null; $downloadStatus = $null; $downloadBytes = $null; $downloadError = $null
    if ($isEnvelope -and $hasData -and $downloadUrl) {
        $downloadFile = Join-Path $RunFolder 'downloaded_file.bin'
        $dlUri = $null
        try { $dlUri = [Uri]$downloadUrl } catch { $dlUri = $null }
        if (-not $dlUri -or -not $dlUri.IsAbsoluteUri) {
            $downloadStatus = 0
            $downloadError  = 'DownloadLocation is not a valid absolute URL'
            Write-Log "Download SKIPPED – $downloadError" 'Red'
        } else {
            $baseHost   = try { ([Uri]$eff.BaseUrl).Host } catch { '' }
            $attachAuth = ($dlUri.Host -ieq $baseHost)   # only trust the bearer token to the same AOS host
            $dlHeaders  = if ($attachAuth) { @{ Authorization = "Bearer $accessToken" } } else { @{} }
            if ($attachAuth -and $dlUri.Scheme -ne 'https') {
                Write-Log 'Warning: DownloadLocation is http on the AOS host — bearer token will be sent over cleartext.' 'Yellow'
            }
            $safeUrl    = $dlUri.GetLeftPart([System.UriPartial]::Path)   # drop SAS/query params from logs
            Write-Log "Downloading export file… ($safeUrl) [auth: $(if ($attachAuth) {'bearer'} else {'none/SAS'})]" 'Cyan'
            $dlSw = [System.Diagnostics.Stopwatch]::StartNew()
            try {
                $dlResp        = Invoke-WebRequest -Uri $downloadUrl -Method GET `
                                     -Headers $dlHeaders -OutFile $downloadFile -PassThru -UseBasicParsing
                $dlSw.Stop()
                $downloadStatus= [int]$dlResp.StatusCode
                $downloadBytes = if (Test-Path $downloadFile) { (Get-Item $downloadFile).Length } else { 0 }
                Write-Log "Downloaded $downloadBytes bytes in $($dlSw.ElapsedMilliseconds)ms → $downloadFile" 'Green'
            } catch {
                $dlSw.Stop()
                $downloadStatus= if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
                $downloadError = $_.Exception.Message
                Write-Log "Download FAILED (HTTP $downloadStatus) – $downloadError" 'Red'
            }
        }
    }

    # The export is only "secured" once the real bytes are on disk; auto-ack must wait for this so a
    # failed download never removes the message from the queue.
    $dataSecured = if (-not $hasData) { $false }
                   elseif ($isEnvelope) { [bool]$downloadUrl -and ($downloadStatus -ge 200 -and $downloadStatus -lt 300) -and ($downloadBytes -gt 0) }
                   else { $true }   # legacy raw package: the dequeue body itself is the data

    # ── Optional auto-ack: echo the dequeue ActivityMessage back to /ack ──
    # The /ack endpoint binds the request body to an ActivityMessage object, so the body MUST be
    # sent as application/json (the dequeue envelope IS that ActivityMessage). For legacy raw-package
    # responses, fall back to posting the bytes with the original content type.
    $ackStatus = $null; $ackPass = $null; $ackDurationMs = $null; $ackError = $null; $ackAttempts = $null
    if ($eff.AutoAck -and $hasData -and $dataSecured) {
        Write-Log 'Auto-ack: posting the dequeue ActivityMessage back to /ack…' 'Cyan'
        # Envelope responses are the ActivityMessage itself → application/json. Legacy raw-package
        # responses fall back to the original content type. Invoke-AckPost retries the transient
        # "ActivityMessage was not specified in the body" 400 that load-balanced D365 nodes emit when
        # the POST body intermittently fails to bind (the message is not consumed on that failure).
        $ackContentType = if ($isEnvelope) { 'application/json' } else { $contentType }
        $ackResult = Invoke-AckPost -Uri $eff.AckUrl -Token $accessToken -BodyBytes $payloadBytes -ContentType $ackContentType
        $ackStatus     = $ackResult.StatusCode
        $ackError      = $ackResult.Error
        $ackDurationMs = $ackResult.DurationMs
        $ackAttempts   = $ackResult.Attempts
        $ackPass       = ($ackStatus -ge 200 -and $ackStatus -lt 300)
        $attemptNote   = if ($ackAttempts -gt 1) { " after $ackAttempts attempts" } else { '' }
        if ($ackPass) { Write-Log "Acknowledged (HTTP $ackStatus, $($ackDurationMs)ms$attemptNote) — message marked received" 'Green' }
        else          { Write-Log "Ack FAILED (HTTP $ackStatus, $($ackDurationMs)ms$attemptNote) – $ackError" 'Red' }
    } elseif ($eff.AutoAck -and $hasData -and -not $dataSecured) {
        Write-Log 'Auto-ack SKIPPED: export file was not downloaded successfully — message left on queue for retry.' 'Yellow'
    } elseif ($eff.AutoAck -and -not $hasData) {
        Write-Log 'Auto-ack skipped: nothing to acknowledge (queue empty).' 'Yellow'
    }

    Remove-Variable accessToken -ErrorAction SilentlyContinue

    # Effective pass reflects the whole requested operation, not just the dequeue transport:
    # when there was data, it must have been secured (downloaded); when auto-acking, the ack must succeed.
    $effectivePass = $httpPass
    if ($httpPass -and $hasData) {
        if ($isEnvelope) { $effectivePass = $dataSecured }
        if ($eff.AutoAck) { $effectivePass = $effectivePass -and ($ackPass -eq $true) }
    }

    # Flatten + redact response headers
    $headersFlat = @{}
    foreach ($key in $rawHeaders.Keys) {
        if ($key -iin @('Authorization', 'x-ms-token')) { $headersFlat[$key] = '[REDACTED]'; continue }
        $headersFlat[$key] = $rawHeaders[$key] -join ', '
    }

    [ordered]@{
        runId         = $RunId
        timestamp     = (Get-Date -Format 'o')
        profileId     = $eff.ProfileId
        label         = $eff.Label
        environment   = $eff.BaseUrl
        endpointType  = $eff.EndpointType
        activityId    = $eff.ActivityId
        dequeueUrl    = $eff.DequeueUrl
        statusCode    = $statusCode
        durationMs    = $durationMs
        pass          = $effectivePass
        transportPass = $httpPass
        hasData       = $hasData
        isEnvelope    = $isEnvelope
        isDataPackage = $isZip
        bytes         = $payloadLen
        contentType   = $contentType
        downloadUrl   = $downloadUrl
        downloadStatusCode = $downloadStatus
        downloadBytes = $downloadBytes
        downloadFile  = $downloadFile
        downloadError = $downloadError
        error         = $errText
        autoAck       = $eff.AutoAck
        ackUrl        = if ($eff.AutoAck) { $eff.AckUrl } else { $null }
        ackStatusCode = $ackStatus
        ackPass       = $ackPass
        ackDurationMs = $ackDurationMs
        ackAttempts   = $ackAttempts
        ackError      = $ackError
        headers       = $headersFlat
        bodyPreview   = $previewText
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $RunFolder 'result.json') -Encoding UTF8

    Write-Host ''
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    Write-Host '  DEQUEUE SUMMARY' -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    [PSCustomObject]@{
        Environment     = $eff.BaseUrl
        ActivityId      = $eff.ActivityId
        Status          = $statusCode
        'Duration (ms)' = $durationMs
        Bytes           = $payloadLen
        Payload         = if ($isEnvelope) { if ($hasData) { 'Message (downloadable)' } else { 'No message' } } elseif ($isZip) { 'Data package (ZIP)' } elseif ($hasData) { 'File' } else { 'No message' }
        Downloaded      = if ($null -eq $downloadStatus) { 'n/a' } elseif ($downloadStatus -ge 200 -and $downloadStatus -lt 300) { "$downloadBytes bytes" } else { "Failed (HTTP $downloadStatus)" }
        Acked           = if (-not $eff.AutoAck) { 'n/a' } elseif ($ackPass) { "Yes (HTTP $ackStatus)" } elseif ($null -ne $ackStatus) { "Failed (HTTP $ackStatus)" } elseif ($hasData) { 'Skipped (download failed)' } else { 'Skipped (empty)' }
        Pass            = if ($effectivePass) { '✓' } else { '✗' }
    } | Format-Table -AutoSize
    Write-Host "Raw dequeue body saved to: $dequeueFile" -ForegroundColor Cyan
    Write-Host "Results saved to: $RunFolder" -ForegroundColor Cyan
}

# ── acknowledgment (standalone) ───────────────────────────────────────────────
if ($eff.EndpointType -eq 'acknowledgment') {

    Write-Log 'Requesting bearer token…'
    $tok         = Get-BearerToken $eff
    $accessToken = $tok.Token
    Write-Log "Token obtained in $($tok.ElapsedMs) ms (expires_in=$($tok.ExpiresIn)s)" 'Green'

    # Read the prior dequeue response. The /ack endpoint binds the body to an ActivityMessage object,
    # so JSON envelopes MUST be sent as application/json text; legacy raw packages go as octet-stream.
    $ackBytes   = [System.IO.File]::ReadAllBytes($eff.AckBodyFile)
    $ackText    = [System.Text.Encoding]::UTF8.GetString($ackBytes)
    $ackIsJson  = ($ackText.TrimStart() -match '^\{')

    Write-Log "Sending POST ack ($($ackBytes.Count) bytes from $($eff.AckBodyFile), $(if ($ackIsJson) {'application/json'} else {'application/octet-stream'}))…"
    $ackContentType = if ($ackIsJson) { 'application/json' } else { 'application/octet-stream' }
    # Invoke-AckPost retries the transient "ActivityMessage was not specified in the body" 400 that
    # load-balanced D365 nodes emit when the POST body intermittently fails to bind.
    $ackResult  = Invoke-AckPost -Uri $eff.AckUrl -Token $accessToken -BodyBytes $ackBytes -ContentType $ackContentType
    $statusCode = $ackResult.StatusCode
    $body       = $ackResult.Body
    $rawHeaders = $ackResult.Headers
    $errText    = $ackResult.Error
    $ackAttempts = $ackResult.Attempts
    Remove-Variable accessToken -ErrorAction SilentlyContinue

    $durationMs = $ackResult.DurationMs
    $pass       = ($statusCode -ge 200 -and $statusCode -lt 300)

    $headersFlat = @{}
    foreach ($key in $rawHeaders.Keys) {
        if ($key -iin @('Authorization', 'x-ms-token')) { $headersFlat[$key] = '[REDACTED]'; continue }
        $headersFlat[$key] = $rawHeaders[$key] -join ', '
    }

    [ordered]@{
        runId        = $RunId
        timestamp    = (Get-Date -Format 'o')
        profileId    = $eff.ProfileId
        label        = $eff.Label
        environment  = $eff.BaseUrl
        endpointType = $eff.EndpointType
        activityId   = $eff.ActivityId
        ackUrl       = $eff.AckUrl
        ackBodyFile  = $eff.AckBodyFile
        ackBodyBytes = $ackBytes.Count
        statusCode   = $statusCode
        durationMs   = $durationMs
        ackAttempts  = $ackAttempts
        pass         = $pass
        error        = $errText
        headers      = $headersFlat
        body         = $body
    } | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $RunFolder 'result.json') -Encoding UTF8
    ($body | Out-String) | Set-Content (Join-Path $RunFolder 'response_body.txt') -Encoding UTF8

    Write-Host ''
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    Write-Host '  ACK SUMMARY' -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    [PSCustomObject]@{
        Environment     = $eff.BaseUrl
        ActivityId      = $eff.ActivityId
        Status          = $statusCode
        'Duration (ms)' = $durationMs
        Pass            = if ($pass) { '✓' } else { '✗' }
        Notes           = if ($errText) { $errText } else { 'Message marked received' }
    } | Format-Table -AutoSize
    if ($pass) { Write-Log "Acknowledged (HTTP $statusCode, $($durationMs)ms)" 'Green' }
    else       { Write-Log "Ack FAILED (HTTP $statusCode, $($durationMs)ms) – $errText" 'Red' }
    Write-Host "Results saved to: $RunFolder" -ForegroundColor Cyan
}

# ── execution-id-lookup (GetExecutionIdByMessageId) ───────────────────────────
# ── execution-errors    (GetExecutionErrors)        ───────────────────────────
if ($eff.EndpointType -in @('execution-id-lookup', 'execution-errors')) {

    Write-Log 'Requesting bearer token…'
    $tok         = Get-BearerToken $eff
    $accessToken = $tok.Token
    Write-Log "Token obtained in $($tok.ElapsedMs) ms (expires_in=$($tok.ExpiresIn)s)" 'Green'

    if ($eff.EndpointType -eq 'execution-id-lookup') {
        $targetUrl   = $eff.ExecIdUrl
        $requestBody = "{`"_messageId`":`"$($eff.MessageId)`"}"
        $inputLabel  = 'MessageId'; $inputValue = $eff.MessageId
    } else {
        $targetUrl   = $eff.ExecErrorsUrl
        $requestBody = "{`"executionId`":`"$($eff.ExecutionId)`"}"
        $inputLabel  = 'ExecutionId'; $inputValue = $eff.ExecutionId
    }

    $reqHeaders = @{ Authorization = "Bearer $accessToken"; 'Content-Type' = 'application/json' }

    Write-Log "Sending POST… ($targetUrl)"
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    try {
        $response   = Invoke-WebRequest -Uri $targetUrl -Method POST `
                          -Headers $reqHeaders -Body $requestBody -UseBasicParsing
        $sw.Stop()
        $statusCode = [int]$response.StatusCode
        $body       = $response.Content
        $rawHeaders = $response.Headers
        $errText    = $null
    } catch {
        $sw.Stop()
        $statusCode = if ($_.Exception.Response) { [int]$_.Exception.Response.StatusCode } else { 0 }
        $body       = $_.ErrorDetails.Message
        $rawHeaders = @{}
        $errText    = $_.Exception.Message
    }
    Remove-Variable accessToken -ErrorAction SilentlyContinue

    $durationMs = $sw.ElapsedMilliseconds
    $pass       = ($statusCode -ge 200 -and $statusCode -lt 300)

    # OData wraps scalar/list results in { "value": ... }; surface that when present
    $resultValue = $body
    try {
        $parsed = $body | ConvertFrom-Json -ErrorAction Stop
        if ($parsed.PSObject.Properties['value']) { $resultValue = $parsed.value }
    } catch { }

    $headersFlat = @{}
    foreach ($key in $rawHeaders.Keys) {
        if ($key -iin @('Authorization', 'x-ms-token')) { $headersFlat[$key] = '[REDACTED]'; continue }
        $headersFlat[$key] = $rawHeaders[$key] -join ', '
    }

    [ordered]@{
        runId        = $RunId
        timestamp    = (Get-Date -Format 'o')
        profileId    = $eff.ProfileId
        label        = $eff.Label
        environment  = $eff.BaseUrl
        endpointType = $eff.EndpointType
        targetUrl    = $targetUrl
        input        = @{ $inputLabel = $inputValue }
        statusCode   = $statusCode
        durationMs   = $durationMs
        pass         = $pass
        error        = $errText
        result       = $resultValue
        headers      = $headersFlat
        body         = $body
    } | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $RunFolder 'result.json') -Encoding UTF8
    ($body | Out-String) | Set-Content (Join-Path $RunFolder 'response_body.txt') -Encoding UTF8

    $titleText = if ($eff.EndpointType -eq 'execution-id-lookup') { 'EXECUTION ID LOOKUP SUMMARY' } else { 'EXECUTION ERRORS SUMMARY' }
    Write-Host ''
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    Write-Host "  $titleText" -ForegroundColor Cyan
    Write-Host '──────────────────────────────────────────────────────' -ForegroundColor Cyan
    $resultText = ($resultValue | Out-String).Trim()
    [PSCustomObject]@{
        Environment     = $eff.BaseUrl
        $inputLabel     = $inputValue
        Status          = $statusCode
        'Duration (ms)' = $durationMs
        Pass            = if ($pass) { '✓' } else { '✗' }
        Result          = if ($errText) { $errText }
                          elseif ($resultText.Length -gt 120) { $resultText.Substring(0, 120) + '…' }
                          else { $resultText }
    } | Format-Table -AutoSize
    if ($pass) { Write-Log "Succeeded (HTTP $statusCode, $($durationMs)ms)" 'Green' }
    else       { Write-Log "FAILED (HTTP $statusCode, $($durationMs)ms) – $errText" 'Red'; if ($body) { Write-Log "Body: $body" 'Yellow' } }
    Write-Host "Results saved to: $RunFolder" -ForegroundColor Cyan
}
