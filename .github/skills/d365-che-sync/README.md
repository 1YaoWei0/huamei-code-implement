# d365-che-sync

Synchronizes the AxDB database schema to reflect D365 F&O model changes — tables, fields, indexes, views, and data entities.

> **CHE/Tier-1 environments only.** This skill requires IIS (W3SVC). It will not run on UDE environments.

---

## What It Does

| Step | Tool | Description |
|---|---|---|
| 1 | CHE guard | Verifies W3SVC (IIS) is present |
| 2 | Auto-detect | Finds `PackagesLocalDirectory` if `-MetadataPath` is not provided |
| 3 | Sync list | Builds object list from model metadata (model-only mode) |
| 4 | `SyncEngine.exe` | Applies schema changes to AxDB |

---

## Quick Start

Ask Copilot:
> *"Sync the MyModel model"*
> *"DB sync MyModel"*
> *"Full sync MyModel"*

Copilot will invoke this skill automatically and run:

```powershell
# Model-only sync (default)
& ".github\skills\d365-che-sync\scripts\d365-che-sync.ps1" -ModelId "MyModel"

# Full database sync
& ".github\skills\d365-che-sync\scripts\d365-che-sync.ps1" -ModelId "MyModel" -FullSync
```

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | Model module name, e.g. `MyModel` |
| `-PackageName` | No | `$ModelId` | Package folder name — only needed when the package and model have different names |
| `-MetadataPath` | No | Auto-detected | Full path to `PackagesLocalDirectory` |
| `-DbSqlServer` | No | `localhost` | SQL Server hostname for the AxDB business database |
| `-DbName` | No | `AxDB` | Business database name |
| `-FullSync` | No | *(off)* | Switch — performs a full schema sync instead of model-only |

### Auto-detection

If `-MetadataPath` is omitted, the script checks these locations in order and uses the first valid path it finds:

1. `K:\AOSService\PackagesLocalDirectory`
2. `C:\AOSService\PackagesLocalDirectory`

A path is valid if it contains an `ApplicationPlatform` subfolder.

---

## Sync Modes

| Mode | Flag | SyncEngine mode | Speed | When to use |
|---|---|---|---|---|
| Model-only | *(none)* | `partiallist` | Fast | Day-to-day development |
| Full | `-FullSync` | `fullall` | Slow | After platform update or pulling from another model |

In model-only mode the sync list is built dynamically from the model's metadata folders:

| Folder | Objects included |
|---|---|
| `AxTable` | New tables defined in the model |
| `AxTableExtension` | Base table names (`.{ModelId}` suffix stripped) |
| `AxView` | Views defined in the model |
| `AxDataEntityView` | Data entities defined in the model |

---

## Logs

All output is written to:

```
%USERPROFILE%\.copilot\logs\d365-sync-<ModelId>-<yyyy-MM-dd_HH-mm-ss>.log
```

The log directory is created automatically if it does not exist.

---

## Error Handling

| Failure | Behaviour |
|---|---|
| W3SVC not found | Exits immediately with a red CHE error banner |
| Sync fails | Exits with non-zero code and prints the log path |

---

## Related Skills

| Skill | When to use |
|---|---|
| [d365-che-build](../d365-che-build/README.md) | Code changes only — no schema sync needed |
| [d365-che-buildsync](../d365-che-buildsync/README.md) | Code **and** schema changes — runs build then sync in one shot |
