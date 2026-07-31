# refresh-axdb (CHE) Skill

Fully automates refreshing the local D365 Finance & Operations development database (`AxDB`) from a `.bacpac` backup file exported from a UAT or production environment. The skill handles every step end-to-end — from downloading tools through to cutting over the live database and restarting services.

---

## Table of Contents

- [Overview](#overview)
- [How It Works — Step by Step](#how-it-works--step-by-step)
  - [Step 0 — Initialize State](#step-0--initialize-state)
  - [Step 1 — Download SqlPackage](#step-1--download-sqlpackage)
  - [Step 2 — DB Preflight Checks](#step-2--db-preflight-checks)
  - [Step 3 — Import the .bacpac](#step-3--import-the-bacpac)
  - [Step 4 — Run Post-Import SQL Fixup Script](#step-4--run-post-import-sql-fixup-script)
  - [Step 5 — Enable Change Tracking](#step-5--enable-change-tracking)
  - [Step 6 — Stop D365 Services](#step-6--stop-d365-services)
  - [Step 7 — Rename Databases (Cutover)](#step-7--rename-databases-cutover)
  - [Step 8 — Restart D365 Services](#step-8--restart-d365-services)
- [Prerequisites](#prerequisites)
- [Parameters](#parameters)
- [Usage](#usage)
- [Database Lifecycle](#database-lifecycle)
- [Connection Management](#connection-management)
- [Rollback Procedure](#rollback-procedure)
- [After the Skill Completes](#after-the-skill-completes)
- [Troubleshooting](#troubleshooting)
- [Reference](#reference)

---

## Overview

In a D365 F&O development environment, developers regularly need to refresh their local `AxDB` database with a copy of data from UAT or production. The standard Microsoft process involves:

1. Exporting a `.bacpac` from LCS
2. Using SqlPackage to import it locally
3. Running post-import SQL fixup scripts
4. Cutting over the databases (renaming the new one into place)

This skill automates all of those steps, including downloading SqlPackage itself, so the developer only needs to have the `.bacpac` file ready before invoking it.

---

## How It Works — Step by Step

### Step 0 — Initialize State

Before any work begins, the skill initializes shared state that is reused by every subsequent step.

The following values are established and written to `$env:TEMP\axdb_refresh_state.ps1`:

| Variable | Value |
|---|---|
| `$BacpacPath` | Path to the source `.bacpac` file (validated to exist) |
| `$TargetDatabase` | `AxDB_<yyyyMMdd_HHmmss>` — generated once at startup so all steps reference the same name |
| `$SqlPackageDir` | Directory where SqlPackage will be downloaded |
| `$SqlInstance` | SQL Server instance name |
| `$SqlPackageExe` | Full path to `SqlPackage.exe` |
| `$SqlCmd` | Path to `sqlcmd.exe` (resolved from PATH, or falls back to the known Tier-1 VM path) |

Two validations run immediately:

- **`.bacpac` file exists** — throws if the file is not found at the specified path.
- **`$TargetDatabase` character whitelist** — throws if the generated name contains anything outside `[A-Za-z0-9_]`. This guards against locale/timezone edge cases producing an invalid SQL identifier.
- **`sqlcmd` availability** — resolves `sqlcmd` from `PATH`; if not found, falls back to `C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE`. Throws if neither location exists.

The resolved `$TargetDatabase` name is printed to output so you have a reference for rollback if needed.

---

### Step 1 — Download SqlPackage

The skill downloads the latest SqlPackage for Windows (.NET) from Microsoft's official evergreen URL:

```
https://aka.ms/sqlpackage-windows
```

The zip is downloaded to `%TEMP%`, extracted to `D:\SqlPackage\`, and the zip is cleaned up afterward. If `SqlPackage.exe` already exists at that path (from a prior run), the download is skipped.

SqlPackage is the Microsoft-supported command-line tool for `.bacpac` import/export operations. It must be used instead of SSMS restore because `.bacpac` is a logical export, not a physical backup.

---

### Step 2 — DB Preflight Checks

Before importing, the skill runs two preflight checks to ensure the rename at cutover cannot fail partway through.

#### Check 1 — Existing staging database

The skill checks whether a database named `AxDB_<timestamp>` already exists on the local SQL Server. A name collision is extremely unlikely given the timestamp precision, but if one occurs the user is prompted to confirm dropping it before import proceeds.

#### Check 2 — Existing `AxDB_orig`

The skill checks whether `AxDB_orig` already exists from a **previous refresh**. If it does, the skill stops and presents three choices **before any services are touched or any cutover is attempted**:

| Choice | Action |
|---|---|
| `A` — Abort | Exit; handle `AxDB_orig` manually, then re-run |
| `D` — Drop | Drop `AxDB_orig` permanently (cannot be undone) |
| `R` — Rename | Archive it as `AxDB_orig_<yyyyMMdd_HHmmss>` and continue |

Performing this check upfront ensures the rename from `AxDB → AxDB_orig` cannot fail mid-cutover (after services are already down and both databases are in `SINGLE_USER` mode), which would otherwise require manual SQL recovery.

---

### Step 3 — Import the `.bacpac`

The skill runs the following SqlPackage command to import the `.bacpac` into a **new staging database** (e.g. `AxDB_20250610_143022`, based on the timestamp at startup):

```
SqlPackage.exe
  /a:import
  /sf:"D:\Exportedbacpac\my.bacpac"
  /tsn:localhost
  /tdn:AxDB_20250610_143022
  /p:CommandTimeout=1200
  /TargetTrustServerCertificate:True
```

Key points:
- **Windows authentication** (`/TargetUser`/`/TargetPassword` are intentionally omitted) — the current Windows user must have `sysadmin` rights on SQL Server.
- **`CommandTimeout=1200`** — individual SQL commands within the import are allowed up to 20 minutes. Large databases with many tables or indexes may require this.
- **`TargetTrustServerCertificate:True`** — required for local SQL instances that use a self-signed certificate.
- The import goes to `AxDB_<timestamp>`, **not** `AxDB`, so the live development environment is unaffected during the (potentially lengthy) import phase.
- Import can take **30–90 minutes** depending on database size and disk speed.

---

### Step 4 — Run Post-Import SQL Fixup Script

After import, the `.bacpac` contains logins and references tied to the source environment (UAT/production). A fixup script is run against `AxDB_<timestamp>` to make it usable on the local dev VM.

#### Live fetch from Microsoft Learn

The skill **fetches the fixup SQL directly from the Microsoft Learn documentation at runtime** every time it runs:

```
https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat?accept=text/markdown
```

Using the `?accept=text/markdown` parameter returns the raw Markdown source of the article. The skill isolates the `## Update the database` section and extracts the first `sql` fenced code block from it using a regex. This means the skill will automatically pick up any corrections or additions Microsoft makes to the script without requiring an update to the skill itself.

If the documentation page cannot be reached, or the expected section or SQL block cannot be parsed, the skill prints an error message with the documentation URL and **exits immediately**. The database cutover steps (renaming, service restart) are not attempted, leaving `AxDB_<timestamp>` in place so you can address the issue and re-run.

#### What the fixup script does

The script is written to a temporary `.sql` file and executed via `sqlcmd -i` (the `-i` flag is required because the script uses `GO` batch separators, which are not supported by the inline `-Q` flag).

If `sqlcmd` exits with a non-zero code, the skill **aborts immediately** — the database cutover steps (renaming, service restart) are not attempted, leaving `AxDB_<timestamp>` in place so you can address the issue and re-run.

| Action | Detail |
|---|---|
| Re-create DB users from local logins | `axdeployuser`, `axdbadmin`, `axmrruntimeuser`, `axretaildatasyncuser`, `axretailruntimeuser`, `axdeployextuser`, `NT AUTHORITY\NETWORK SERVICE` |
| Assign role memberships | `axdeployuser` and `axdbadmin` get `db_owner`; `axmrruntimeuser` gets `db_datareader` + `db_datawriter`; `NT AUTHORITY\NETWORK SERVICE` gets `db_owner` |
| Fix document storage providers | Resets `docuvalue` records with `storageproviderid = 1` (Azure Blob) to `storageproviderid = 0` (database storage), clearing access information |
| Refresh Commerce full-text indexes | Drops old stored procedures and re-activates all full-text indexes in the `COMMERCEFULLTEXTCATALOG` catalog |
| Ensure retail channel DB record | Creates a `Default` entry in `RETAILCONNDATABASEPROFILE` and links it to all retail channels if the entry does not already exist |

Source: [Microsoft Learn — Update the database](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat#update-the-database)

---

### Step 5 — Enable Change Tracking

Change tracking is required for D365 data sync features. It is turned on against `AxDB_<timestamp>` with a 6-day retention window and auto-cleanup enabled:

```sql
ALTER DATABASE [AxDB_<timestamp>]
SET CHANGE_TRACKING = ON (CHANGE_RETENTION = 6 DAYS, AUTO_CLEANUP = ON);
```

---

### Step 6 — Stop D365 Services

Before any database rename can occur, the three core D365 Windows services must be stopped to release their connections to the current `AxDB`:

| Service Name | Display Name |
|---|---|
| `W3SVC` | World Wide Web Publishing Service (IIS — hosts the D365 AOS web application) |
| `DynamicsAXBatch` | Microsoft Dynamics 365 Unified Operations: Batch Management Service |
| `MR2012ProcessService` | Management Reporter 2012 Process Service |

Each service is stopped with `Stop-Service -Force` and the skill waits up to 60 seconds for each to reach the `Stopped` state before proceeding. Services already stopped are skipped.

---

### Step 7 — Rename Databases (Cutover)

This is the cutover step. The entire sequence is written to a temporary `.sql` file and executed via a **single `sqlcmd` invocation** so that all six T-SQL statements run within the same session:

```sql
-- Step 1: kick connections and acquire exclusive access
ALTER DATABASE [AxDB]                  SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
ALTER DATABASE [AxDB_<timestamp>]      SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
-- Step 2: rename both databases
ALTER DATABASE [AxDB]                  MODIFY NAME = [AxDB_orig];
ALTER DATABASE [AxDB_<timestamp>]      MODIFY NAME = [AxDB];
-- Step 3: restore multi-user on both
ALTER DATABASE [AxDB]                  SET MULTI_USER;
ALTER DATABASE [AxDB_orig]             SET MULTI_USER;
```

**Why a single session matters:**  
When each statement is issued in a separate `sqlcmd` invocation, there is a window between calls where another process (SSMS, a monitoring agent, etc.) can acquire the `SINGLE_USER` slot before the rename runs, causing the rename to fail intermittently. Executing all six statements in one session holds the exclusive lock continuously from `SET SINGLE_USER` through both renames to `SET MULTI_USER`, eliminating that race.

**Why `SINGLE_USER WITH ROLLBACK IMMEDIATE` first?**  
Even after services are stopped, residual connections from SSMS, monitoring tools, or other processes can still hold handles to the databases. `SET SINGLE_USER WITH ROLLBACK IMMEDIATE` immediately kills all existing connections and rolls back any open transactions, then prevents new connections from being established (except the one issuing the command). This ensures the rename cannot be blocked by a lingering connection.

After both renames complete, both databases are returned to `MULTI_USER` mode.

---

### Step 8 — Restart D365 Services

The same three services stopped in Step 6 are restarted. Each service is started with `Start-Service` and the skill waits up to 60 seconds for each to reach the `Running` state.

---

## Prerequisites

Before invoking this skill, ensure:

1. **`.bacpac` file is available** at `D:\Exportedbacpac\my.bacpac`.  
   To obtain this file: go to LCS → your project → Asset Library → Database backups, and download the latest UAT export. See [Export a database](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat#export-the-database).

2. **SQL Server is running** and accessible as `localhost`.

3. **Current Windows user has `sysadmin` rights** on the local SQL Server instance.  
   This is the default for Tier-1 developer VMs provisioned by Microsoft.

4. **Current Windows user has local administrator rights** to start/stop Windows services.

5. **No critical work in progress** on the local D365 environment — the skill stops IIS (and therefore the AOS web app), the Batch service, and Management Reporter during the cutover. This is non-disruptive for solo developer VMs but be aware if others share the machine.

The skill does **not** require you to stop services manually beforehand — it handles that in Step 6.

---

## Parameters

All parameters have sensible defaults that match a standard Tier-1 developer VM setup. Override them only if your environment differs.

| Parameter | Default | Description |
|---|---|---|
| `$BacpacPath` | `D:\Exportedbacpac\my.bacpac` | Full path to the source `.bacpac` file |
| `$TargetDatabase` | `AxDB_<yyyyMMdd_HHmmss>` (generated at startup) | Name of the staging database created during import. Must contain only letters, digits, and underscores (`[A-Za-z0-9_]+`). Must not already exist (or answer `Y` when prompted to drop it). |
| `$SqlPackageDir` | `D:\SqlPackage` | Directory where SqlPackage is downloaded and extracted |
| `$SqlInstance` | `localhost` | SQL Server instance name or `HOST\INSTANCE` for named instances |

---

## Usage

### Default (recommended for most developers)

```powershell
# 1. Download your .bacpac from LCS and place it at:
#      D:\Exportedbacpac\my.bacpac

# 2. Invoke the skill via the Copilot skill runner.
#    All parameters use their defaults — no arguments needed.
```

### Custom `.bacpac` path

```powershell
$BacpacPath = 'E:\Backups\production_20250610.bacpac'
```

### Named SQL Server instance

```powershell
$SqlInstance = 'DEVVM01\MSSQLSERVER2019'
```

### Different staging database name

```powershell
$TargetDatabase = 'AxDB_FromProd'
```

> **Note:** If you use a custom `$TargetDatabase`, the rename step will still move it to `[AxDB]` — the parameter only controls the staging database name during import and fixup.

---

## Database Lifecycle

The following diagram shows how database names change across the process:

```
Before skill runs:
  [AxDB]                  ← live development database

During import (Steps 1–5, live environment unaffected):
  [AxDB]                  ← still live
  [AxDB_<timestamp>]      ← staging: being imported, fixed up, change-tracking enabled

After cutover (Steps 6–8):
  [AxDB]                  ← newly imported database (was AxDB_<timestamp>)
  [AxDB_orig]             ← previous live database (kept for rollback)
```

**By default, `AxDB_orig` is not deleted by the skill after cutover; it is preserved as a rollback point.** If an `AxDB_orig` already exists when the skill starts, Step 2 allows you to explicitly choose whether to drop/archive that existing database during preflight. After a successful refresh, you may also delete the final `AxDB_orig` manually once you are satisfied the new database is working correctly, to reclaim disk space.

---

## Connection Management

During the rename step, the skill explicitly clears all connections from both databases before issuing any rename:

- `SET SINGLE_USER WITH ROLLBACK IMMEDIATE` is issued on **both** `AxDB` and `AxDB_<timestamp>` before either is renamed.
- This immediately kills any remaining connections (SSMS windows, monitoring agents, etc.) and rolls back open transactions.
- The `WITH ROLLBACK IMMEDIATE` clause does not wait — it terminates connections instantly.
- After both renames succeed, both `AxDB` (new) and `AxDB_orig` (old) are restored to `MULTI_USER`.

This means you do not need to close SSMS or any other SQL connections manually before running the skill.

---

## Rollback Procedure

If the new database has issues and you need to revert to the original:

1. Stop the three D365 services:
   ```powershell
   Stop-Service W3SVC, DynamicsAXBatch, MR2012ProcessService -Force
   ```

2. Run the following in SSMS or sqlcmd (connected to `master`), replacing `AxDB_<timestamp>` with the staging name printed during Step 0 at the start of the skill run:
   ```sql
   ALTER DATABASE [AxDB]               SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   ALTER DATABASE [AxDB_orig]          SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
   ALTER DATABASE [AxDB]               MODIFY NAME = [AxDB_<timestamp>];
   ALTER DATABASE [AxDB_orig]          MODIFY NAME = [AxDB];
   ALTER DATABASE [AxDB]               SET MULTI_USER;
   ALTER DATABASE [AxDB_<timestamp>]   SET MULTI_USER;
   ```

3. Restart the three D365 services:
   ```powershell
   Start-Service W3SVC, DynamicsAXBatch, MR2012ProcessService
   ```

The rollback hint is also printed at the end of every successful skill run.

---

## After the Skill Completes

Once the skill finishes, the new database is live. Before doing development work, perform a **database synchronization** from Visual Studio:

1. Open Visual Studio on the developer VM.
2. Open the AOT for your model.
3. Go to **Dynamics 365 → Synchronize database**.
4. Wait for the sync to complete.

This step ensures that any schema differences between the bacpac and the current codebase are reconciled. It cannot be automated within this skill because it requires the D365 Visual Studio tooling to be connected to the running AOS.

---

## Troubleshooting

| Symptom | Likely cause | Fix |
|---|---|---|
| `Bacpac file not found at ...` | File not at the expected path | Download the `.bacpac` from LCS Asset Library and place it at `D:\Exportedbacpac\my.bacpac` (or pass a custom `$BacpacPath`) |
| `TargetDatabase contains invalid characters` | `$TargetDatabase` has spaces, hyphens, or other special characters | Use only letters, digits, and underscores in the database name, e.g. `AxDB_20250610` |
| `The database already exists` during import | A staging database with the auto-generated name already exists (extremely unlikely) | Answer `Y` at the prompt, or drop manually in SSMS |
| `'AxDB_orig' already exists` prompt at startup | A previous refresh left `AxDB_orig` in place | Choose `D` to drop it (if no longer needed for rollback), `R` to archive it with a timestamp, or `A` to abort and handle it manually |
| `sqlcmd not found on PATH` | SQL Server client tools not installed or not on PATH | The skill automatically falls back to `C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE`. If that path also doesn't exist, install SQL Server Management Studio or the standalone SQL Server command-line tools |
| Import times out mid-way | Large database (>200 GB) or slow disk | Increase `/p:CommandTimeout=` in the script parameters, and ensure the `.bacpac` is on a local SSD, not a network share |
| `Cannot find the login 'axdeployuser'` during fixup | The local SQL Server is missing standard D365 logins | Create the missing login in SSMS under **Security → Logins**, then re-run only the fixup SQL manually against `AxDB_<timestamp>` |
| Fixup script exits non-zero and skill aborts | A login step failed or the MS fixup SQL changed structure | Review the sqlcmd output above the error, fix the login or apply the fixup SQL manually against `AxDB_<timestamp>`, then re-run from Step 4 (or proceed straight to Step 6 if fixup was applied manually) |
| Rename fails: `database is being used` | A connection persists despite `SINGLE_USER WITH ROLLBACK IMMEDIATE` | In SSMS, run `SELECT * FROM sys.dm_exec_sessions WHERE database_id = DB_ID('AxDB')` to identify connections; kill them with `KILL <spid>`, then re-run the rename commands manually |
| Service fails to stop within 60 seconds | Service is hung or waiting on a dependency | Stop the service manually via `services.msc` or `Stop-Service <name> -Force`, then re-run the skill or proceed with the rename manually |
| D365 web app returns 500 after restart | AOS failed to start cleanly against the new database | Check Windows Event Log → Application for AOS errors; run a Visual Studio DB sync; if errors persist, consider rolling back (see [Rollback Procedure](#rollback-procedure)) |
| `syncengine.exe exited with code -1` during DB sync | Platform version mismatch between source environment and target | Check the event log for the expected version number, then run: `UPDATE SQLSYSTEMVARIABLES SET VALUE = '<expected>' WHERE PARM = 'DBVERSION'` |

---

## Reference

- [Export and import a database — Microsoft Learn](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat)
- [Import the database (specific section)](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat#import-the-database)
- [Update the database — post-import SQL script](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/database/dbmovement-scenario-exportuat#update-the-database)
- [Download SqlPackage — Microsoft Learn](https://learn.microsoft.com/en-us/sql/tools/sqlpackage/sqlpackage-download)
- [SqlPackage import action reference](https://learn.microsoft.com/en-us/sql/tools/sqlpackage/sqlpackage-import)
