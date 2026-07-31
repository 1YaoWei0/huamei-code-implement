# d365-che-build

Compiles a D365 F&O X++ model — labels, X++ code, and cross-references — then resets IIS to apply the changes.

> **CHE/Tier-1 environments only.** This skill requires IIS (W3SVC). It will not run on UDE environments.

---

## What It Does

| Step | Tool | Description |
|---|---|---|
| 1 | CHE guard | Verifies W3SVC (IIS) is present |
| 2 | Auto-detect | Finds `PackagesLocalDirectory` if `-MetadataPath` is not provided |
| 3 | `LabelC.exe` | Compiles label files into satellite assemblies |
| 4 | `xppc.exe` | Compiles X++ code and writes cross-references to `DYNAMICSXREFDB` |
| 5 | `iisreset.exe` | Restarts IIS so the AOS picks up the new binaries |

---

## Quick Start

Ask Copilot:
> *"Build the MyModel model"*
> *"Compile MyModel"*
> *"Recompile the X++ for MyModel"*

Copilot will invoke this skill automatically and run:

```powershell
& ".github\skills\d365-che-build\scripts\d365-che-build.ps1" -ModelId "MyModel"
```

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | Model module name, e.g. `MyModel` |
| `-PackageName` | No | `$ModelId` | Package folder name — only needed when the package and model have different names |
| `-MetadataPath` | No | Auto-detected | Full path to `PackagesLocalDirectory` |
| `-XrefSqlServer` | No | `localhost` | SQL Server hostname for the cross-reference database (`DYNAMICSXREFDB`) |

### Auto-detection

If `-MetadataPath` is omitted, the script checks these locations in order and uses the first valid path it finds:

1. `K:\AOSService\PackagesLocalDirectory`
2. `C:\AOSService\PackagesLocalDirectory`

A path is valid if it contains an `ApplicationPlatform` subfolder.

---

## Logs

All output is written to:

```
%USERPROFILE%\.copilot\logs\d365-build-<ModelId>-<yyyy-MM-dd_HH-mm-ss>.log
```

The log directory is created automatically if it does not exist.

---

## Error Handling

| Failure | Behaviour |
|---|---|
| W3SVC not found | Exits immediately with a red CHE error banner |
| Label compile fails | Exits — X++ build and IIS reset are skipped |
| X++ build fails | Exits — IIS reset is skipped |
| IIS reset fails | Exits with non-zero code |

Exit codes `7` and `8` from `xppc.exe` are treated as warnings (success).

---

## Related Skills

| Skill | When to use |
|---|---|
| [d365-che-sync](../d365-che-sync/README.md) | Schema changes only — no code compile needed |
| [d365-che-buildsync](../d365-che-buildsync/README.md) | Code **and** schema changes — runs build then sync in one shot |
