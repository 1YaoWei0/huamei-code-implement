# d365-che-buildsync

Compiles a D365 F&O X++ model and synchronizes the AxDB schema in one operation — the standard full-cycle development command.

> **CHE/Tier-1 environments only.** This skill requires IIS (W3SVC). It will not run on UDE environments.

---

## What It Does

This is a **convenience wrapper** that runs [`d365-che-build`](../d365-che-build/README.md) followed by [`d365-che-sync`](../d365-che-sync/README.md) in sequence:

| Phase | Delegates to | Steps |
|---|---|---|
| **Build** | `d365-che-build.ps1` | CHE guard → label compile → X++ compile → IIS reset |
| **Sync** | `d365-che-sync.ps1` | CHE guard → build sync list → SyncEngine |

If the build phase fails, the sync phase is not attempted.

---

## Quick Start

Ask Copilot:
> *"Build and sync MyModel"*
> *"Compile and sync MyModel"*
> *"Full build and sync for MyModel"*

Copilot will invoke this skill automatically and run:

```powershell
# Build + model-only sync (default)
& ".github\skills\d365-che-buildsync\scripts\d365-che-buildsync.ps1" -ModelId "MyModel"

# Build + full database sync
& ".github\skills\d365-che-buildsync\scripts\d365-che-buildsync.ps1" -ModelId "MyModel" -FullSync
```

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | Model module name, e.g. `MyModel` |
| `-PackageName` | No | `$ModelId` | Package folder name — only needed when the package and model have different names |
| `-MetadataPath` | No | Auto-detected | Full path to `PackagesLocalDirectory` |
| `-DbSqlServer` | No | `localhost` | SQL Server hostname for the AxDB business database. The build phase's xref SQL server is not surfaced here (defaults to `localhost`) |
| `-DbName` | No | `AxDB` | Business database name |
| `-FullSync` | No | *(off)* | Switch — performs a full schema sync instead of model-only after the build |

---

## When to Use Each Mode

| Scenario | Command |
|---|---|
| Day-to-day model development | `d365-che-buildsync` (no flag) |
| After adding a new field to a table extension | `d365-che-buildsync` (no flag) |
| After a platform update or pulling from another model | `d365-che-buildsync -FullSync` |
| First-time environment setup | `d365-che-buildsync -FullSync` |
| Code changes only — no schema changes | Use [`d365-che-build`](../d365-che-build/README.md) |
| Schema changes only — no code changes | Use [`d365-che-sync`](../d365-che-sync/README.md) |

---

## Logs

Each underlying script writes its own timestamped log to:

```
%USERPROFILE%\.copilot\logs\d365-build-<ModelId>-<yyyy-MM-dd_HH-mm-ss>.log
%USERPROFILE%\.copilot\logs\d365-sync-<ModelId>-<yyyy-MM-dd_HH-mm-ss>.log
```

---

## Error Handling

The wrapper propagates the exit code from whichever phase fails. Each underlying script prints its own error banner and log path in red before exiting.

---

## Related Skills

| Skill | When to use |
|---|---|
| [d365-che-build](../d365-che-build/README.md) | Code changes only — no schema sync needed |
| [d365-che-sync](../d365-che-sync/README.md) | Schema changes only — no code compile needed |
