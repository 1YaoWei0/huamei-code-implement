---
name: refresh-axdb
description: >
  Refreshes the local D365 F&O development database by importing a .bacpac file into a staging
  database (AxDB_{timestamp}), downloading SqlPackage automatically, fetching the current post-import
  SQL fixup script live from MS Learn at runtime (exits if unreachable), stopping D365
  services, renaming AxDB → AxDB_orig and AxDB_{timestamp} → AxDB, then restarting services.
  The original database is kept as AxDB_orig for rollback. Validates $TargetDatabase against
  a safe character whitelist. Aborts before cutover if the fixup script fails. Checks for an
  existing AxDB_orig before touching services and prompts to abort, drop, or archive it.
  Runs the full SINGLE_USER → rename → MULTI_USER sequence in a single sqlcmd session to
  eliminate race conditions between separate invocations.
---


# Refresh AxDB from .bacpac

This skill imports a `.bacpac` database backup into a new staging database (`AxDB_<timestamp>`) on the
local SQL Server, runs the required post-import SQL fixup scripts, and then automatically
performs the full database cutover (stop services → rename databases → restart services).

## Prerequisites

- The `.bacpac` file has already been downloaded and placed at `D:\Exportedbacpac\my.bacpac`.
- D365 F&O services can be running — the skill stops them automatically before the cutover.
- The local SQL Server instance is running and accessible as `localhost`.
- The current Windows user has `sysadmin` rights on SQL Server (default on Tier-1 VMs) and admin rights to manage Windows services.

## Execution Model

**CRITICAL:** Run each step as a **separate `powershell` tool call** with `mode="sync"`.
**Do NOT bundle steps together. Do NOT proceed to the next step until the current step completes successfully.**

State shared between steps (TargetDatabase name, paths, sqlcmd path) is persisted to
`$env:TEMP\axdb_refresh_state.ps1` and dot-sourced at the start of each step.

Use these `initial_wait` values per step:

| Step | initial_wait |
|---|---|
| Step 0 - Init | 15 |
| Step 1 - SqlPackage | 120 |
| Step 2 - DB preflight | 30 |
| Step 3 - Import bacpac | 7200 |
| Step 4 - Fixup SQL | 120 |
| Step 5 - Change tracking | 30 |
| Step 6 - Stop services | 60 |
| Step 7 - Rename databases | 30 |
| Step 8 - Start services | 60 |

If a sync call moves to background (initial_wait elapsed), use `read_powershell` to wait for the
completion notification — **do not start the next step until the current shellId has exited**.

---

## Step 0 - Initialize state

```powershell
$BacpacPath     = 'D:\Exportedbacpac\my.bacpac'
$TargetDatabase = "AxDB_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
$SqlPackageDir  = 'D:\SqlPackage'
$SqlInstance    = 'localhost'
$StateFile      = "$env:TEMP\axdb_refresh_state.ps1"

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $BacpacPath)) {
    throw "Bacpac file not found at '$BacpacPath'. Download it from LCS and place it there."
}

if ($TargetDatabase -notmatch '^[A-Za-z0-9_]+$') {
    throw "TargetDatabase '$TargetDatabase' contains invalid characters."
}

$sqlcmd = 'sqlcmd'
$sqlcmdFallback = 'C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE'
if (-not (Get-Command $sqlcmd -ErrorAction SilentlyContinue)) {
    if (Test-Path $sqlcmdFallback) { $sqlcmd = $sqlcmdFallback }
    else { throw "sqlcmd not found on PATH or at '$sqlcmdFallback'." }
}

@"
`$BacpacPath     = '$BacpacPath'
`$TargetDatabase = '$TargetDatabase'
`$SqlPackageDir  = '$SqlPackageDir'
`$SqlInstance    = '$SqlInstance'
`$SqlPackageExe  = '$SqlPackageDir\SqlPackage.exe'
`$SqlCmd         = '$sqlcmd'
"@ | Out-File -FilePath $StateFile -Encoding UTF8 -Force

Write-Host "State initialized." -ForegroundColor Green
Write-Host "  TargetDatabase : $TargetDatabase"
Write-Host "  BacpacPath     : $BacpacPath"
Write-Host "  sqlcmd         : $sqlcmd"
Write-Host "  StateFile      : $StateFile"
```

---

## Step 1 - Download SqlPackage

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

Write-Host "=== Step 1: Download SqlPackage ===" -ForegroundColor Cyan

if (-not (Test-Path $SqlPackageDir)) {
    New-Item -ItemType Directory -Path $SqlPackageDir -Force | Out-Null
}

if (Test-Path $SqlPackageExe) {
    Write-Host "SqlPackage already present at '$SqlPackageExe' - skipping download." -ForegroundColor Yellow
} else {
    $sqlPackageZip = Join-Path $env:TEMP 'sqlpackage-windows.zip'
    Write-Host "Downloading SqlPackage from https://aka.ms/sqlpackage-windows ..."
    Invoke-WebRequest -Uri 'https://aka.ms/sqlpackage-windows' -OutFile $sqlPackageZip -UseBasicParsing
    Write-Host "Extracting to '$SqlPackageDir' ..."
    Expand-Archive -Path $sqlPackageZip -DestinationPath $SqlPackageDir -Force
    Remove-Item $sqlPackageZip -Force
    if (-not (Test-Path $SqlPackageExe)) {
        throw "SqlPackage.exe not found in '$SqlPackageDir' after extraction."
    }
    Write-Host "SqlPackage extracted successfully." -ForegroundColor Green
}

Write-Host "Step 1 complete." -ForegroundColor Green
```

---

## Step 2 - DB preflight checks

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 2: DB preflight checks ===" -ForegroundColor Cyan

Write-Host "  Checking for existing '$TargetDatabase' ..."
$checkDb = & $SqlCmd -S $SqlInstance -E -Q "SELECT name FROM sys.databases WHERE name = '$TargetDatabase'" -h -1 2>&1
if ($checkDb -match $TargetDatabase) {
    $answer = Read-Host "Database '$TargetDatabase' already exists. Drop it and continue? (Y/N)"
    if ($answer -notin @('Y','y')) { throw "Aborted. Drop '$TargetDatabase' manually and re-run." }
    Write-Host "Dropping '$TargetDatabase' ..."
    & $SqlCmd -S $SqlInstance -E -Q "ALTER DATABASE [$TargetDatabase] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [$TargetDatabase];"
    Write-Host "Dropped." -ForegroundColor Green
}

Write-Host "  Checking for existing 'AxDB_orig' ..."
$checkOrig = & $SqlCmd -S $SqlInstance -E -Q "SELECT name FROM sys.databases WHERE name = N'AxDB_orig'" -h -1 2>&1
if ($checkOrig -match 'AxDB_orig') {
    Write-Warning "'AxDB_orig' already exists from a previous refresh."
    Write-Host "Choose how to proceed:" -ForegroundColor Yellow
    Write-Host "  A - Abort  (handle AxDB_orig manually, then re-run)" -ForegroundColor Yellow
    Write-Host "  D - Drop   AxDB_orig permanently (cannot be undone)" -ForegroundColor Yellow
    Write-Host "  R - Rename AxDB_orig to AxDB_orig_<timestamp> and keep it" -ForegroundColor Yellow
    $origAnswer = Read-Host "Choice [A/D/R]"
    switch ($origAnswer.ToUpper()) {
        'A' { throw "Aborted. Resolve 'AxDB_orig' manually in SSMS, then re-run." }
        'D' {
            Write-Host "Dropping 'AxDB_orig' ..."
            & $SqlCmd -S $SqlInstance -E -Q "ALTER DATABASE [AxDB_orig] SET SINGLE_USER WITH ROLLBACK IMMEDIATE; DROP DATABASE [AxDB_orig];"
            if ($LASTEXITCODE -ne 0) { throw "Failed to drop 'AxDB_orig'." }
            Write-Host "Dropped." -ForegroundColor Green
        }
        'R' {
            $archivedName = "AxDB_orig_$(Get-Date -Format 'yyyyMMdd_HHmmss')"
            Write-Host "Renaming 'AxDB_orig' -> '$archivedName' ..."
            & $SqlCmd -S $SqlInstance -E -Q "ALTER DATABASE [AxDB_orig] MODIFY NAME = [$archivedName];"
            if ($LASTEXITCODE -ne 0) { throw "Failed to rename 'AxDB_orig'." }
            Write-Host "Renamed to '$archivedName'." -ForegroundColor Green
        }
        default { throw "Invalid choice '$origAnswer'. Aborted." }
    }
}

Write-Host "Step 2 complete - preflight passed." -ForegroundColor Green
```

---

## Step 3 - Import bacpac

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 3: Import bacpac into '$TargetDatabase' ===" -ForegroundColor Cyan
Write-Host "This may take 30-90 minutes. Please wait ..."

& "$SqlPackageExe" `
    /a:import `
    /sf:"$BacpacPath" `
    /tsn:"$SqlInstance" `
    /tdn:"$TargetDatabase" `
    /p:CommandTimeout=1200 `
    /TargetTrustServerCertificate:True

if ($LASTEXITCODE -ne 0) {
    throw "SqlPackage import failed with exit code $LASTEXITCODE."
}

Write-Host "Step 3 complete - import finished." -ForegroundColor Green
```

---

## Step 4 - Post-import SQL fixup

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'
$ProgressPreference    = 'SilentlyContinue'

Write-Host "=== Step 4: Fetch and run post-import SQL fixup ===" -ForegroundColor Cyan

$docUrl = 'https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat?accept=text/markdown'
$postImportSql = $null

try {
    Write-Host "Fetching SQL from MS Learn: $docUrl ..."
    $markdown = (Invoke-WebRequest -Uri $docUrl -UseBasicParsing -TimeoutSec 30).Content

    $sectionMatch = [regex]::Match($markdown, '(?s)## Update the database.*?(?=\r?\n## |\Z)')
    if ($sectionMatch.Success) {
        $sqlMatch = [regex]::Match($sectionMatch.Value, '(?s)```sql\r?\n(.*?)```')
        if ($sqlMatch.Success) {
            $postImportSql = $sqlMatch.Groups[1].Value.Trim()
            Write-Host "Fixup SQL extracted from live documentation." -ForegroundColor Green
        } else {
            throw "Found '## Update the database' section but no sql code block. Documentation structure may have changed."
        }
    } else {
        throw "Could not find '## Update the database' section. Documentation structure may have changed."
    }
} catch {
    Write-Error "Failed to fetch fixup SQL from MS Learn.`n$_`n`nReview: $docUrl"
    exit 1
}

$fixupSqlFile = Join-Path $env:TEMP 'axdb_postimport_fixup.sql'
$postImportSql | Out-File -FilePath $fixupSqlFile -Encoding UTF8 -Force

Write-Host "Running fixup script on [$TargetDatabase] ..."
& $SqlCmd -S $SqlInstance -E -d $TargetDatabase -i $fixupSqlFile

if ($LASTEXITCODE -ne 0) {
    Remove-Item $fixupSqlFile -Force -ErrorAction SilentlyContinue
    throw "Fixup script failed (exit $LASTEXITCODE). Aborting before cutover. Fix then re-run from Step 4."
}

Remove-Item $fixupSqlFile -Force
Write-Host "Step 4 complete - fixup script applied." -ForegroundColor Green
```

---

## Step 5 - Enable change tracking

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 5: Enable change tracking on '$TargetDatabase' ===" -ForegroundColor Cyan

& $SqlCmd -S $SqlInstance -E -Q "ALTER DATABASE [$TargetDatabase] SET CHANGE_TRACKING = ON (CHANGE_RETENTION = 6 DAYS, AUTO_CLEANUP = ON);"

if ($LASTEXITCODE -ne 0) {
    Write-Warning "Change tracking may not have been enabled. Check SQL Server output above."
} else {
    Write-Host "Step 5 complete - change tracking enabled." -ForegroundColor Green
}
```

---

## Step 6 - Stop D365 services

```powershell
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 6: Stop D365 services ===" -ForegroundColor Cyan

$services = @('W3SVC', 'DynamicsAXBatch', 'MR2012ProcessService')
foreach ($svc in $services) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($null -eq $s) { Write-Warning "Service '$svc' not found - skipping."; continue }
    if ($s.Status -ne 'Stopped') {
        Write-Host "Stopping '$($s.DisplayName)' ..."
        Stop-Service -Name $svc -Force
        $s.WaitForStatus('Stopped', (New-TimeSpan -Seconds 60))
        Write-Host "  Stopped." -ForegroundColor Green
    } else {
        Write-Host "  '$($s.DisplayName)' already stopped." -ForegroundColor Gray
    }
}

Write-Host "Step 6 complete - all services stopped." -ForegroundColor Green
```

---

## Step 7 - Rename databases (cutover)

```powershell
. "$env:TEMP\axdb_refresh_state.ps1"
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 7: Rename databases (cutover) ===" -ForegroundColor Cyan

$cutoverSql = @"
ALTER DATABASE [AxDB] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
ALTER DATABASE [$TargetDatabase] SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
ALTER DATABASE [AxDB] MODIFY NAME = [AxDB_orig];
ALTER DATABASE [$TargetDatabase] MODIFY NAME = [AxDB];
ALTER DATABASE [AxDB] SET MULTI_USER;
ALTER DATABASE [AxDB_orig] SET MULTI_USER;
"@

$cutoverSqlFile = Join-Path $env:TEMP 'axdb_cutover.sql'
$cutoverSql | Out-File -FilePath $cutoverSqlFile -Encoding UTF8 -Force

Write-Host "Executing atomic cutover (single sqlcmd session) ..."
& $SqlCmd -S $SqlInstance -E -i $cutoverSqlFile
$cutoverExitCode = $LASTEXITCODE
Remove-Item $cutoverSqlFile -Force -ErrorAction SilentlyContinue

if ($cutoverExitCode -ne 0) {
    throw "Cutover failed (exit $cutoverExitCode). Databases may be in SINGLE_USER mode - check sys.databases in SSMS."
}

Write-Host "Step 7 complete - database renamed." -ForegroundColor Green
Write-Host "  [AxDB]      = freshly imported database"
Write-Host "  [AxDB_orig] = previous database (rollback target)"
```

---

## Step 8 - Restart D365 services

```powershell
$ErrorActionPreference = 'Stop'

Write-Host "=== Step 8: Restart D365 services ===" -ForegroundColor Cyan

$services = @('W3SVC', 'DynamicsAXBatch', 'MR2012ProcessService')
foreach ($svc in $services) {
    $s = Get-Service -Name $svc -ErrorAction SilentlyContinue
    if ($null -eq $s) { Write-Warning "Service '$svc' not found - skipping."; continue }
    Write-Host "Starting '$($s.DisplayName)' ..."
    Start-Service -Name $svc
    $s.WaitForStatus('Running', (New-TimeSpan -Seconds 60))
    Write-Host "  Running." -ForegroundColor Green
}

Remove-Item "$env:TEMP\axdb_refresh_state.ps1" -Force -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "================================================================" -ForegroundColor Green
Write-Host "  AxDB refresh complete!" -ForegroundColor Green
Write-Host "================================================================" -ForegroundColor Green
Write-Host "  Active AxDB  : [AxDB]       (freshly imported)" -ForegroundColor White
Write-Host "  Previous AxDB: [AxDB_orig]  (kept as rollback)" -ForegroundColor White
Write-Host ""
Write-Host "  Next step: Run a full database synchronization from Visual Studio." -ForegroundColor Yellow
Write-Host "================================================================" -ForegroundColor Green
```

---

## Parameters (defaults used in Step 0)

| Parameter | Default | Description |
|---|---|---|
| `$BacpacPath` | `D:\Exportedbacpac\my.bacpac` | Full path to the source .bacpac file |
| `$TargetDatabase` | `AxDB_<yyyyMMdd_HHmmss>` (generated at startup) | Name for the newly imported database |
| `$SqlPackageDir` | `D:\SqlPackage` | Directory where SqlPackage will be downloaded and extracted |
| `$SqlInstance` | `localhost` | SQL Server instance name |

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Bacpac file not found` | File not at default path | Download the .bacpac from LCS and place it at `D:\Exportedbacpac\my.bacpac` |
| SqlPackage import fails with `The database already exists` | Staging DB already exists | Answer `Y` when prompted, or drop it manually |
| `sqlcmd not found` | SQL Server client tools not on PATH | Tools are at `C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE` - the skill falls back automatically |
| Import times out | Large database (>200 GB) | Increase `/p:CommandTimeout=` in Step 3 |
| Post-import fixup reports `Cannot find the login` | Login (e.g. `axdeployuser`) doesn't exist | Create it manually in SSMS under Security -> Logins, then re-run Step 4 |
| Rename fails with `database is being used` | Active connection despite SINGLE_USER | Kill remaining connections in SSMS, then run the rename SQL manually |
| Need to roll back to original AxDB | New database has issues | Stop services, run: `ALTER DATABASE [AxDB] MODIFY NAME = [AxDB_<timestamp>]; ALTER DATABASE [AxDB_orig] MODIFY NAME = [AxDB];` then restart services |

## Reference

- [Import the database - Microsoft Learn](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat#import-the-database)
- [Download SqlPackage - Microsoft Learn](https://learn.microsoft.com/en-us/sql/tools/sqlpackage/sqlpackage-download)
