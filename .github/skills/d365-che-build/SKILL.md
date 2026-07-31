---
name: d365-che-build
description: Compiles a D365 F&O X++ model — labels, X++ code, and cross-references — then resets
  IIS to apply changes. Use when code or label changes need to be compiled, when D365 is not
  reflecting recent model changes, or when asked to build, compile, or recompile. Does not sync the
  database — use d365-che-sync or d365-che-buildsync for that. CHE/Tier-1 environments only.
---

## Overview

This skill compiles a D365 F&O X++ model and resets IIS. It does **not** synchronize the database — use the `d365-che-sync` skill for that, or `d365-che-buildsync` for both in one shot.

**CHE environments only.** This script verifies that IIS (W3SVC) is present before proceeding. It will not run on UDE environments.

The script lives at (relative to the repo root):
```
.github\skills\d365-che-build\scripts\d365-che-build.ps1
```

---

## Parameters

| Parameter | Required | Default | Description |
|---|---|---|---|
| `-ModelId` | **Yes** | — | The model module name (e.g. `MyModel`) |
| `-PackageName` | No | `$ModelId` | Package/assembly folder name if it differs from the model name |
| `-MetadataPath` | No | Auto-detected | D365 F&O `PackagesLocalDirectory` root |
| `-XrefSqlServer` | No | `localhost` | SQL Server hostname for the cross-reference database (`DYNAMICSXREFDB`) |

---

## What the Script Does

### Step 1 — CHE Guard

Verifies that the `W3SVC` (IIS) Windows service exists. If not found, the script exits immediately with a clear error message — this guards against accidental execution on UDE environments where IIS is not used.

### Step 2 — Metadata Path Detection

If `-MetadataPath` is not provided, the script searches common CHE paths for a valid D365 `PackagesLocalDirectory` (identified by the presence of `ApplicationPlatform`):
- `K:\AOSService\PackagesLocalDirectory`
- `C:\AOSService\PackagesLocalDirectory`

### Step 3 — Label Compile (`LabelC.exe`)

```powershell
LabelC.exe `
  -metadata="<MetadataPath>" `
  -modelmodule="<ModelId>" `
  -output="<MetadataPath>\<PackageName>\Resources" `
  -outlog="<MetadataPath>\..\<ModelId>.CompileLabels.log" `
  -errlog="<MetadataPath>\..\<ModelId>.CompileLabels.xml"
```

Compiles the model label file into satellite assemblies. **Must run before xppc.exe** so the compiler picks up the latest label changes.

### Step 4 — X++ Build (`xppc.exe`)

```powershell
xppc.exe `
  -metadata="<MetadataPath>" `
  -compilermetadata="<MetadataPath>" `
  -xref `
  -xrefSqlServer="<SqlServer>" `
  -xrefDbName="DYNAMICSXREFDB" `
  -appBase="<MetadataPath>\bin" `
  -modelmodule="<ModelId>" `
  -referenceFolder="<MetadataPath>" `
  -refPath="<MetadataPath>\<PackageName>\bin" `
  -output="<MetadataPath>\<PackageName>\bin" `
  -log="<MetadataPath>\..\<ModelId>.BuildModelResult.log" `
  -xmllog="<MetadataPath>\..\<ModelId>.BuildModelResult.xml" `
  -verbose
```

Exit codes `0`, `7`, and `8` are treated as success (warnings only).

### Step 5 — IIS Reset (`iisreset.exe`)

Resets IIS so the newly compiled binaries are picked up by the AOS.

---

## Execution Model

Run the script as a single `powershell` tool call with `mode="sync"` and `initial_wait: 30`.

If the command has not finished after `initial_wait` elapses, use `read_powershell` to continue polling — **use a delay of 30 seconds per poll** until the shell exits. Do not start any follow-up work until the shell has exited.

---

## Usage

```powershell
# Minimal — auto-detect metadata path, use localhost for xref SQL Server
& ".github\skills\d365-che-build\scripts\d365-che-build.ps1" -ModelId "MyModel"

# Explicit overrides
& ".github\skills\d365-che-build\scripts\d365-che-build.ps1" `
    -ModelId "MyModel" `
    -MetadataPath "K:\AOSService\PackagesLocalDirectory" `
    -SqlServer "my-dev-server"
```

---

## Logging

The script writes a timestamped log file to:

```
%USERPROFILE%\.copilot\logs\d365-build-<ModelId>-yyyy-MM-dd_HH-mm-ss.log
```

This location is outside the repository and stable across sessions.

---

## Error Handling

- **CHE guard failure** — exits immediately if W3SVC is not found.
- **Label compile failure** — stops immediately; X++ build and IIS reset are not attempted.
- **Build failure** — stops immediately; IIS reset is not attempted.
- **IIS reset failure** — exits with a non-zero code.
- In all failure cases the full log path is printed in red to the console.

---

## Related Skills

| Skill | Description |
|---|---|
| [d365-che-sync](../d365-che-sync/SKILL.md) | Database sync only |
| [d365-che-buildsync](../d365-che-buildsync/SKILL.md) | Build + sync in one shot |
