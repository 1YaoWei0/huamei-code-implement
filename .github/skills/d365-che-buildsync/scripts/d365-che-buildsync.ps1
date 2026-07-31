#Requires -Version 5.1
<#
.SYNOPSIS
    Compiles a D365 F&O X++ model and synchronizes the AxDB schema in one operation.

.DESCRIPTION
    Convenience wrapper that runs d365-che-build.ps1 followed by d365-che-sync.ps1.
    CHE/Tier-1 environments only — the underlying scripts each verify IIS (W3SVC) is present.

.PARAMETER ModelId
    The model module name (e.g. MyModel). Required.

.PARAMETER PackageName
    The package/assembly folder name inside PackagesLocalDirectory.
    Defaults to ModelId when the package and model share the same name.

.PARAMETER MetadataPath
    Full path to PackagesLocalDirectory. Auto-detected if not provided.

.PARAMETER DbSqlServer
    SQL Server hostname for the AxDB business database. Defaults to localhost.
    The build phase uses its own -XrefSqlServer (defaults to localhost) for the
    cross-reference database and is not surfaced here.

.PARAMETER DbName
    Business database name. Defaults to AxDB.

.PARAMETER FullSync
    When set, performs a full schema sync instead of model-only after the build.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$ModelId,

    [string]$PackageName,

    [string]$MetadataPath,

    [string]$DbSqlServer = 'localhost',

    [string]$DbName = 'AxDB',

    [switch]$FullSync
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$repoRoot    = Resolve-Path (Join-Path $PSScriptRoot '..\..\..\..\')
$buildScript = Join-Path $repoRoot '.github\skills\d365-che-build\scripts\d365-che-build.ps1'
$syncScript  = Join-Path $repoRoot '.github\skills\d365-che-sync\scripts\d365-che-sync.ps1'

# Resolve the current PowerShell host executable so child scripts run in a separate
# process. This is required because d365-che-build.ps1 and d365-che-sync.ps1 both
# call `exit` on completion, which would terminate this session if invoked with `&`.
$psExe = (Get-Process -Id $PID).MainModule.FileName

Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "  D365 Build and Sync — $ModelId" -ForegroundColor Cyan
Write-Host "  $(Get-Date)" -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

function Build-ArgList {
    param([string]$Script, [hashtable]$Params)
    $list = @('-NoProfile', '-NonInteractive', '-File', $Script)
    foreach ($key in $Params.Keys) {
        $val = $Params[$key]
        if ($val -is [bool] -and $val)   { $list += "-$key" }          # switch flags
        elseif ($val -isnot [bool])       { $list += "-$key", $val }    # named params
    }
    return $list
}

# --- Build params (no AxDB SQL server — build only needs xref, defaults to localhost) ---
$buildParams = [ordered]@{ ModelId = $ModelId }
if ($PackageName)  { $buildParams['PackageName']  = $PackageName }
if ($MetadataPath) { $buildParams['MetadataPath'] = $MetadataPath }

# Step 1: Build (includes label compile + iisreset) — run in subprocess
& $psExe @(Build-ArgList $buildScript $buildParams)
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Step 2: Sync — run in subprocess
$syncParams = [ordered]@{ ModelId = $ModelId }
if ($PackageName)  { $syncParams['PackageName']  = $PackageName }
if ($MetadataPath) { $syncParams['MetadataPath'] = $MetadataPath }
$syncParams['DbSqlServer'] = $DbSqlServer
$syncParams['DbName']      = $DbName
if ($FullSync) { $syncParams['FullSync'] = $true }

& $psExe @(Build-ArgList $syncScript $syncParams)
exit $LASTEXITCODE
