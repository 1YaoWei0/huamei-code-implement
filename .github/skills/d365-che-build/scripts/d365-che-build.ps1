#Requires -Version 5.1
<#
.SYNOPSIS
    Compiles a D365 F&O X++ model (labels + X++ + cross-references) and resets IIS.

.DESCRIPTION
    Runs LabelC.exe, xppc.exe, and iisreset.exe for the specified model.
    CHE/Tier-1 environments only — requires IIS (W3SVC) to be present.

.PARAMETER ModelId
    The model module name (e.g. MyModel). Required.

.PARAMETER PackageName
    The package/assembly folder name inside PackagesLocalDirectory.
    Defaults to ModelId when the package and model share the same name.

.PARAMETER MetadataPath
    Full path to PackagesLocalDirectory. Auto-detected if not provided.

.PARAMETER XrefSqlServer
    SQL Server hostname for the cross-reference database (DYNAMICSXREFDB).
    Defaults to localhost.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$ModelId,

    [string]$PackageName,

    [string]$MetadataPath,

    [string]$XrefSqlServer = 'localhost'
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

# --- Defaults ---
if (-not $PackageName) { $PackageName = $ModelId }

# --- Log setup ---
$logDir = "$env:USERPROFILE\.copilot\logs"
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir | Out-Null }
$logFile   = Join-Path $logDir "d365-build-$ModelId.log"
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
        [string[]]$ArgumentList,
        [int[]]$SuccessExitCodes = @(0)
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

    if ($proc.ExitCode -notin $SuccessExitCodes) {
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
Write-Host "  D365 Build — $ModelId" -ForegroundColor Cyan
Write-Host "  $(Get-Date)" -ForegroundColor Cyan
Write-Host "  Log: $logFile" -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan
Write-Log "D365 Build started — ModelId: $ModelId | PackageName: $PackageName | XrefSqlServer: $XrefSqlServer"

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

$binPath    = "$MetadataPath\bin"
$aosLogBase = Split-Path $MetadataPath -Parent
$xrefDb     = 'DYNAMICSXREFDB'

# --- Descriptor Validation ---
# Ensures -ModelId matches <ModelModule> in the descriptor so output lands in the right PLD path.
# -ModelId / <ModelModule> = package folder name (no spaces), e.g. FiveElevenExtension
# <DisplayName> / <Name>   = model source subfolder (may have spaces), e.g. Five Eleven Extension
# Using <DisplayName> as -ModelId would send output to PLD\<DisplayName>\bin (wrong — folder doesn't exist).
$descriptorFolder = "$MetadataPath\$PackageName\Descriptor"
if (Test-Path $descriptorFolder) {
    $descriptorFiles = @(Get-ChildItem "$descriptorFolder\*.xml" -ErrorAction SilentlyContinue | Sort-Object Name)
    if ($descriptorFiles) {
        [xml]$descriptorXml = Get-Content $descriptorFiles[0].FullName -Raw
        $modelModuleNode = $descriptorXml.SelectSingleNode('//*[local-name()="ModelModule"]')
        if ($modelModuleNode) {
            if ($modelModuleNode.InnerText -ne $ModelId) {
                Write-Host ''
                Write-Host '============================================================' -ForegroundColor Red
                Write-Host '  MODEL ID MISMATCH — BUILD ABORTED' -ForegroundColor Red
                Write-Host "  -ModelId passed:   '$ModelId'" -ForegroundColor Red
                Write-Host "  <ModelModule> in descriptor: '$($modelModuleNode.InnerText)'" -ForegroundColor Red
                Write-Host '  Pass the <ModelModule> value (no spaces) as -ModelId.' -ForegroundColor Red
                Write-Host '  Using <DisplayName> as -ModelId sends output to the wrong PLD path.' -ForegroundColor Red
                Write-Host '============================================================' -ForegroundColor Red
                throw "ModelId mismatch: -ModelId='$ModelId' but descriptor <ModelModule>='$($modelModuleNode.InnerText)'. Pass the <ModelModule> value (no spaces)."
            }
            Write-Log "Descriptor validated: <ModelModule> '$($modelModuleNode.InnerText)' matches -ModelId '$ModelId'"
        } else {
            Write-Log "No <ModelModule> element found in descriptor '$($descriptorFiles[0].FullName)' — skipping ModelModule validation." 'WARN'
        }
    } else {
        Write-Log "No descriptor XML found in '$descriptorFolder' — skipping ModelModule validation." 'WARN'
    }
} else {
    Write-Log "Descriptor folder not found at '$descriptorFolder' — skipping ModelModule validation." 'WARN'
}

# --- Build ---
try {
    Invoke-Step -Label 'Label Compile (LabelC.exe)' `
                -FilePath "$binPath\LabelC.exe" `
                -ArgumentList @(
                    "-metadata=`"$MetadataPath`"",
                    "-modelmodule=`"$ModelId`"",
                    "-output=`"$MetadataPath\$PackageName\Resources`"",
                    "-outlog=`"$aosLogBase\$ModelId.CompileLabels.log`"",
                    "-errlog=`"$aosLogBase\$ModelId.CompileLabels.xml`""
                )

    Invoke-Step -Label 'X++ Build (xppc.exe)' `
                -FilePath "$binPath\xppc.exe" `
                -SuccessExitCodes @(0, 7, 8) `
                -ArgumentList @(
                    "-metadata=`"$MetadataPath`"",
                    "-compilermetadata=`"$MetadataPath`"",
                    '-xref',
                    "-xrefSqlServer=`"$XrefSqlServer`"",
                    "-xrefDbName=`"$xrefDb`"",
                    "-appBase=`"$binPath`"",
                    "-modelmodule=`"$ModelId`"",
                    "-referenceFolder=`"$MetadataPath`"",
                    "-refPath=`"$MetadataPath\$PackageName\bin`"",
                    "-output=`"$MetadataPath\$PackageName\bin`"",
                    "-log=`"$aosLogBase\$ModelId.BuildModelResult.log`"",
                    "-xmllog=`"$aosLogBase\$ModelId.BuildModelResult.xml`"",
                    '-verbose'
                )

    # --- Post-Build Output Verification ---
    # Confirms compiled netmodules landed in the expected PLD package bin folder.
    # If missing, the build likely targeted the wrong ModelId (see descriptor validation above).
    $expectedNetmodules = @(Get-ChildItem "$MetadataPath\$PackageName\bin\Dynamics.AX.$PackageName.*.netmodule" -ErrorAction SilentlyContinue)
    if (-not $expectedNetmodules) {
        Write-Host ''
        Write-Host '============================================================' -ForegroundColor Yellow
        Write-Host '  POST-BUILD WARNING: Expected output not found' -ForegroundColor Yellow
        Write-Host "  Expected: $MetadataPath\$PackageName\bin\Dynamics.AX.$PackageName.*.netmodule" -ForegroundColor Yellow
        Write-Host '  Verify -ModelId matches <ModelModule> in the package descriptor.' -ForegroundColor Yellow
        Write-Host '============================================================' -ForegroundColor Yellow
        Write-Log "WARNING: No Dynamics.AX.$PackageName.*.netmodule found in '$MetadataPath\$PackageName\bin\'" 'WARN'
    } else {
        Write-Log "Post-build verified: $($expectedNetmodules.Count) netmodule(s) in '$MetadataPath\$PackageName\bin\'"
        Write-Host "  Output verified: $($expectedNetmodules.Count) netmodule(s) found ✓" -ForegroundColor Green
    }

    Invoke-Step -Label 'IIS Reset (iisreset.exe)' `
                -FilePath 'iisreset.exe' `
                -ArgumentList @()

    # Wait for the AOS to finish initializing after IIS reset.
    # iisreset.exe returns as soon as IIS starts, but the w3wp.exe app pool takes
    # additional time to load model assemblies and metadata. Polling the AOS root
    # URL ensures the runtime is ready before we declare the build complete.
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  Waiting for AOS to initialize...' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Log 'Polling AOS for readiness...'
    # Derive web.config path relative to MetadataPath (parent = AosService root on CHE).
    # Fall back to localhost if the file is not present (e.g. UDE environments).
    $webConfigPath = Join-Path (Split-Path $MetadataPath -Parent) 'webroot\web.config'
    $aosUrl = 'https://localhost'
    if (Test-Path $webConfigPath) {
        $aosUrlLine = Get-Content $webConfigPath |
            Where-Object { $_ -match "Infrastructure\.HostUrl" -and $_ -match 'value=' } |
            Select-Object -First 1
        $aosUrlMatch = [regex]::Match($aosUrlLine, 'value="([^"]+)"')
        if ($aosUrlMatch.Success) { $aosUrl = $aosUrlMatch.Groups[1].Value }
    } else {
        Write-Log "web.config not found at '$webConfigPath' — falling back to '$aosUrl' for AOS readiness poll." 'WARN'
    }
    Write-Log "AOS URL: $aosUrl"
    $aosReady = $false
    $aosTimeout = 300  # 5 minutes
    $aosStart   = Get-Date
    while (-not $aosReady) {
        Start-Sleep -Seconds 10
        try {
            $resp = Invoke-WebRequest -Uri "$aosUrl/" -UseBasicParsing -TimeoutSec 15 -ErrorAction Stop
            if ($resp.StatusCode -eq 200) {
                $aosReady = $true
                Write-Log "AOS is ready (HTTP 200 in $([int]((Get-Date) - $aosStart).TotalSeconds)s)"
                Write-Host "  AOS ready ✓" -ForegroundColor Green
            }
        } catch {
            $elapsed = [int]((Get-Date) - $aosStart).TotalSeconds
            if ($elapsed -ge $aosTimeout) {
                Write-Log "AOS did not respond within ${aosTimeout}s — proceeding anyway." 'WARN'
                Write-Host "  AOS warm-up timeout — proceeding." -ForegroundColor Yellow
                break
            }
            Write-Host "  AOS not ready yet (${elapsed}s elapsed)..." -ForegroundColor Yellow
        }
    }

    # Restart the batch service so it picks up the newly compiled assembly.
    # iisreset only restarts the IIS web tier; DynamicsAxBatch runs as a separate
    # Windows service and continues loading the old binaries until restarted.
    $batchSvc = Get-Service -Name 'DynamicsAxBatch' -ErrorAction SilentlyContinue
    if ($batchSvc) {
        Write-Host ''
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Host '  Batch Service Restart (DynamicsAxBatch)' -ForegroundColor Cyan
        Write-Host '============================================================' -ForegroundColor Cyan
        Write-Log 'Restarting DynamicsAxBatch service...'
        $batchSvc.Refresh()
        if ($batchSvc.Status -eq 'Running') {
            Restart-Service -Name DynamicsAxBatch -Force -ErrorAction Stop
        } else {
            Start-Service -Name DynamicsAxBatch -ErrorAction Stop
        }
        try {
            $batchSvc.WaitForStatus('Running', (New-TimeSpan -Seconds 60))
        } catch [System.ServiceProcess.TimeoutException] {
            $batchSvc.Refresh()
            throw "DynamicsAxBatch failed to reach Running status within 60 seconds (current: $($batchSvc.Status))."
        }
        Write-Log "DynamicsAxBatch restarted successfully — status: Running"
    } else {
        Write-Log 'DynamicsAxBatch service not found — skipping batch restart.' 'WARN'
    }

    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Green
    Write-Log 'Build finished successfully'
    Write-Host "  Full log saved to: $logFile" -ForegroundColor Green
    Write-Host '============================================================' -ForegroundColor Green
    exit 0
}
catch {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Red
    Write-Host "  BUILD FAILED: $_" -ForegroundColor Red
    Write-Host "  Full log saved to: $logFile" -ForegroundColor Red
    Write-Host '============================================================' -ForegroundColor Red
    exit 1
}
