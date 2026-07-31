---
name: d365-che-buildsync
description: Compiles a D365 F&O X++ model and synchronizes the AxDB schema in one operation —
  the standard full-cycle development command. Use when both code and schema changes need to be
  applied. Prefer this over running d365-che-build and d365-che-sync separately. Partial
  model-only sync by default; pass -FullSync to synchronize the entire database schema.
  CHE/Tier-1 environments only.
---

## Overview

This is a **convenience wrapper** that runs the `d365-che-build` and `d365-che-sync` skills in sequence for a given D365 F&O model:

1. **Label Compile + X++ Build + IIS Reset** — delegates to `d365-che-build` (`d365-che-build.ps1`)
2. **Database Sync** — delegates to `d365-che-sync` (`d365-che-sync.ps1`)

**CHE environments only.** The underlying scripts each verify that IIS (W3SVC) is present before proceeding.

The script lives at (relative to the repo root):
```
.github\skills\d365-che-buildsync\scripts\d365-che-buildsync.ps1
```

Each step must complete successfully before the next begins. If either step fails, the script exits immediately with a non-zero exit code.

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | The model module name (e.g. `MyModel`) |
| `-PackageName` | No | `$ModelId` | Package/assembly folder name if it differs from the model name |
| `-MetadataPath` | No | Auto-detected | D365 F&O `PackagesLocalDirectory` root |
| `-DbSqlServer` | No | `localhost` | SQL Server hostname for the AxDB business database. The build phase uses its own `-XrefSqlServer` (defaults to `localhost`) for the cross-reference database and is not surfaced here |
| `-DbName` | No | `AxDB` | Business database name |
| `-FullSync` | No | *(switch)* | When set, performs a full schema sync instead of model-only |

---

## Sync Modes

| Mode | Flag | What Gets Synced |
|---|---|---|
| **Model-only** *(default)* | *(none)* | All tables, table extensions (base table), views, and data entities defined in the model metadata |
| **Full sync** | `-FullSync` | Entire AxDB schema |

---

## Execution Model

Run the script as a single `powershell` tool call with `mode="sync"` and `initial_wait: 30`.

If the command has not finished after `initial_wait` elapses, use `read_powershell` to continue polling. Use the following delays when polling:

| Phase (detected from output) | `read_powershell` delay |
|---|---|
| Build in progress (label compile / xppc / iisreset) | 30 seconds |
| Sync in progress (SyncEngine) | 60 seconds |

Do not start any follow-up work until the shell has exited.

---

## Usage

### Model-Only Build + Sync (Default)

```powershell
& ".github\skills\d365-che-buildsync\scripts\d365-che-buildsync.ps1" -ModelId "MyModel"
```

### Build + Full Database Sync

```powershell
& ".github\skills\d365-che-buildsync\scripts\d365-che-buildsync.ps1" -ModelId "MyModel" -FullSync
```

---

## When to Use Each Mode

| Scenario | Recommended command |
|---|---|
| Day-to-day model development | default (no flag) |
| After adding new fields to a table extension | default (no flag) |
| After a platform update or pulling from another model | `-FullSync` |
| First-time environment setup | `-FullSync` |
| Build only (no sync needed) | Use `d365-che-build` skill directly |
| Sync only (no build needed) | Use `d365-che-sync` skill directly |

---

## Related Skills

| Skill | Description |
|---|---|
| [d365-che-build](../d365-che-build/SKILL.md) | Compile X++ + IIS reset only |
| [d365-che-sync](../d365-che-sync/SKILL.md) | Database sync only |
