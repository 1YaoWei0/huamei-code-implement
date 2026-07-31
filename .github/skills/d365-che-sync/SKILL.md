---
name: d365-che-sync
description: Synchronizes the AxDB database schema to reflect D365 F&O model changes — tables,
  fields, indexes, views, and data entities. Use when schema changes need to be applied to the
  database, or when asked to sync, db-sync, or synchronize a model. Partial model-only sync by
  default; pass -FullSync after pulling from other models or platform updates. Does not compile
  X++ — use d365-che-build or d365-che-buildsync for that. CHE/Tier-1 environments only.
---

## Overview

This skill synchronizes the **AxDB** database schema using `SyncEngine.exe`. It does **not** compile X++ — use the `d365-che-build` skill for that, or `d365-che-buildsync` for both in one shot.

**CHE environments only.** This script verifies that IIS (W3SVC) is present before proceeding. It will not run on UDE environments.

The script lives at (relative to the repo root):
```
.github\skills\d365-che-sync\scripts\d365-che-sync.ps1
```

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | The model module name (e.g. `MyModel`) |
| `-PackageName` | No | `$ModelId` | Package/assembly folder name if it differs from the model name |
| `-MetadataPath` | No | Auto-detected | D365 F&O `PackagesLocalDirectory` root |
| `-DbSqlServer` | No | `localhost` | SQL Server hostname for the AxDB business database |
| `-DbName` | No | `AxDB` | Business database name |
| `-FullSync` | No | *(switch)* | When set, performs a full schema sync instead of model-only |

---

## Sync Modes

| Mode | Flag | SyncEngine Mode | What Gets Synced |
|---|---|---|---|
| **Model-only** *(default)* | *(none)* | `partiallist` | All tables, table extensions (base table), views, and data entities defined in the model metadata |
| **Full sync** | `-FullSync` | `fullall` | Entire AxDB schema |

Use model-only during normal development — it is significantly faster. Use `-FullSync` after pulling changes from other models or after a platform update.

---

## What the Script Does

### Step 1 — CHE Guard

Verifies that the `W3SVC` (IIS) Windows service exists. If not found, the script exits immediately with a clear error message.

### Step 2 — Metadata Path Detection

If `-MetadataPath` is not provided, the script searches common CHE paths for a valid D365 `PackagesLocalDirectory` (identified by the presence of `ApplicationPlatform`):
- `K:\AOSService\PackagesLocalDirectory`
- `C:\AOSService\PackagesLocalDirectory`

### Step 3 — Build Sync List (model-only mode)

The sync list is built dynamically at runtime by reading the model metadata folders:

| Folder | Objects included |
|---|---|
| `AxTable` | New model tables |
| `AxTableExtension` | Base table names (`.{ModelId}` suffix stripped) |
| `AxView` | Model views |
| `AxDataEntityView` | Model data entities |

---

## Execution Model

Run the script as a single `powershell` tool call with `mode="sync"` and `initial_wait: 60`.

If the command has not finished after `initial_wait` elapses, use `read_powershell` to continue polling — **use a delay of 60 seconds per poll** until the shell exits. Do not start any follow-up work until the shell has exited.

---

## Usage

```powershell
# Model-only sync (default)
& ".github\skills\d365-che-sync\scripts\d365-che-sync.ps1" -ModelId "MyModel"

# Full database sync
& ".github\skills\d365-che-sync\scripts\d365-che-sync.ps1" -ModelId "MyModel" -FullSync

# Explicit overrides
& ".github\skills\d365-che-sync\scripts\d365-che-sync.ps1" `
    -ModelId "MyModel" `
    -SqlServer "my-dev-server" `
    -DbName "AxDB"
```

---

## Logging

The script writes a timestamped log file to:

```
%USERPROFILE%\.copilot\logs\d365-sync-<ModelId>-yyyy-MM-dd_HH-mm-ss.log
```

This location is outside the repository and stable across sessions.

---

## Error Handling

- **CHE guard failure** — exits immediately if W3SVC is not found.
- **Sync failure** — the script exits with a non-zero code and prints the log path in red.

---

## Related Skills

| Skill | Description |
|---|---|
| [d365-che-build](../d365-che-build/SKILL.md) | Compile X++ only |
| [d365-che-buildsync](../d365-che-buildsync/SKILL.md) | Build + sync in one shot |
