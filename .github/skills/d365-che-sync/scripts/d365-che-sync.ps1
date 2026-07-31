#Requires -Version 5.1
<#
.SYNOPSIS
    Synchronizes the AxDB database schema to reflect D365 F&O model changes.

.DESCRIPTION
    Runs SyncEngine.exe for the specified model. Supports model-only (partial) sync
    and full schema sync. CHE/Tier-1 environments only — requires IIS (W3SVC) to be present.

.PARAMETER ModelId
    The model module name (e.g. MyModel). Required.

.PARAMETER PackageName
    The package/assembly folder name inside PackagesLocalDirectory.
    Defaults to ModelId when the package and model share the same name.

.PARAMETER MetadataPath
    Full path to PackagesLocalDirectory. Auto-detected if not provided.

.PARAMETER DbSqlServer
    SQL Server hostname for the AxDB business database.
    Defaults to localhost.

.PARAMETER DbName
    Business database name. Defaults to AxDB.

.PARAMETER FullSync
    When set, performs a full schema sync (fullall) instead of model-only (partiallist).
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

# --- Defaults ---
if (-not $PackageName) { $PackageName = $ModelId }

# --- Log setup ---
$logDir = "$env:USERPROFILE\.copilot\logs"
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$logFile   = Join-Path $logDir "d365-sync-$ModelId.log"
Set-Content -Path $logFile -Value '' -Force

function Write-Log {
    param([string]$Message, [string]$Level = 'INFO')
    $line = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] [$Level] $Message"
    Write-Host $line
    Add-Content -Path $logFile -Value $line
}

function Invoke-Step {
    param(
        [string]$Label,
        [string]$FilePath,
        [string[]]$ArgumentList
    )

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host "  $Label" -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Log "Starting: $Label"
    Write-Log "Executable: $FilePath"

    $invocationId = [System.Guid]::NewGuid().ToString('N')
    $stdoutTmp = "$env:TEMP\d365_stdout_$invocationId.tmp"
    $stderrTmp = "$env:TEMP\d365_stderr_$invocationId.tmp"

    $proc = Start-Process -FilePath $FilePath `
        -ArgumentList $ArgumentList `
        -NoNewWindow -PassThru -Wait `
        -RedirectStandardOutput $stdoutTmp `
        -RedirectStandardError  $stderrTmp

    if (Test-Path $stdoutTmp) {
        $out = Get-Content $stdoutTmp -Raw
        if ($out) {
            Write-Host $out
            Add-Content -Path $logFile -Value $out
        }
        Remove-Item $stdoutTmp -Force
    }

    if (Test-Path $stderrTmp) {
        $err = Get-Content $stderrTmp -Raw
        if ($err) {
            Write-Host $err -ForegroundColor Yellow
            Add-Content -Path $logFile -Value $err
        }
        Remove-Item $stderrTmp -Force
    }

    if ($proc.ExitCode -ne 0) {
        Write-Log "FAILED: $Label - exit code $($proc.ExitCode)" 'ERROR'
        throw "Step '$Label' failed with exit code $($proc.ExitCode). See log: $logFile"
    }

    Write-Log "Completed: $Label"
}

function Find-MetadataPath {
    $candidates = @(
        'K:\AOSService\PackagesLocalDirectory',
        'C:\AOSService\PackagesLocalDirectory'
    )
    foreach ($p in $candidates) {
        if (Test-Path "$p\ApplicationPlatform") { return $p }
    }
    throw "Cannot auto-detect D365 metadata path. Pass -MetadataPath explicitly."
}

# --- Banner ---
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host "  D365 Sync — $ModelId" -ForegroundColor Cyan
Write-Host "  $(Get-Date)" -ForegroundColor Cyan
Write-Host "  Log: $logFile" -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Log "D365 Sync started — ModelId: $ModelId | PackageName: $PackageName | DbSqlServer: $DbSqlServer | FullSync: $($FullSync.IsPresent)"

# --- CHE Guard ---
$iis = Get-Service -Name 'W3SVC' -ErrorAction SilentlyContinue
if (-not $iis) {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Red
    Write-Host '  CHE ENVIRONMENT REQUIRED' -ForegroundColor Red
    Write-Host '  W3SVC (IIS) service not found.' -ForegroundColor Red
    Write-Host '  This script does not support UDE environments.' -ForegroundColor Red
    Write-Host '============================================================' -ForegroundColor Red
    exit 1
}
Write-Log 'CHE guard passed — W3SVC (IIS) service found.'

# --- Metadata Path ---
if (-not $MetadataPath) {
    $MetadataPath = Find-MetadataPath
    Write-Log "Metadata path auto-detected: $MetadataPath"
} else {
    if (-not (Test-Path $MetadataPath)) {
        throw "Metadata path not found: $MetadataPath"
    }
    Write-Log "Metadata path (explicit): $MetadataPath"
}

$binPath = "$MetadataPath\bin"

# --- Build sync arguments ---
$syncArgs = @(
    "-metadatabinaries=`"$MetadataPath`"",
    "-connect=`"Data Source=$DbSqlServer;Initial Catalog=$DbName;Integrated Security=True;Enlist=True;Application Name=SyncEngine`"",
    '-fallbacktonative=False',
    '-raiseDataEntityViewSyncNotification'
)

if (-not $FullSync) {
    Write-Log "Building model-only sync list from metadata — $ModelId..."
    $modelMetaRoot = "$MetadataPath\$PackageName\$ModelId"

    if (-not (Test-Path $modelMetaRoot)) {
        throw "Model metadata root not found: '$modelMetaRoot'. Verify -ModelId ('$ModelId') and -PackageName ('$PackageName') are correct and the model exists under '$MetadataPath'."
    }

    $tables    = Get-ChildItem "$modelMetaRoot\AxTable"          -Filter '*.xml' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty BaseName
    $tableExts = Get-ChildItem "$modelMetaRoot\AxTableExtension" -Filter '*.xml' -ErrorAction SilentlyContinue | ForEach-Object { $_.BaseName -replace "\.$ModelId$", '' }
    $views     = Get-ChildItem "$modelMetaRoot\AxView"           -Filter '*.xml' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty BaseName
    $entities  = Get-ChildItem "$modelMetaRoot\AxDataEntityView" -Filter '*.xml' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty BaseName

    $syncList = @($tables) + @($tableExts) + @($views) + @($entities) |
        Where-Object { $_ } | Sort-Object -Unique

    if ($syncList.Count -eq 0) {
        throw "Sync list is empty for model '$ModelId' at '$modelMetaRoot'. The model has no tables, table extensions, views, or data entities to sync. Use -FullSync if a full schema sync is intended."
    }

    Write-Log "Sync list: $($syncList.Count) objects (tables: $($tables.Count), extensions: $(($tableExts | Sort-Object -Unique).Count), views: $($views.Count), entities: $($entities.Count))"

    $syncArgs += "-syncmode=`"partiallist`""
    $syncArgs += "-synclist=`"$($syncList -join ',')`""
    $syncLabel = "Database Sync - $ModelId only (SyncEngine.exe)"
} else {
    $syncArgs += '-syncmode=fullall'
    $syncLabel = 'Database Sync - Full (SyncEngine.exe)'
}

# --- Sync ---
try {
    Invoke-Step -Label $syncLabel `
                -FilePath "$binPath\SyncEngine.exe" `
                -ArgumentList $syncArgs

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Green
    Write-Log 'Sync finished successfully'
    Write-Host "  Full log saved to: $logFile" -ForegroundColor Green
    Write-Host '============================================================' -ForegroundColor Green
    exit 0
}
catch {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Red
    Write-Host "  SYNC FAILED: $_" -ForegroundColor Red
    Write-Host "  Full log saved to: $logFile" -ForegroundColor Red
    Write-Host '============================================================' -ForegroundColor Red
    exit 1
}
