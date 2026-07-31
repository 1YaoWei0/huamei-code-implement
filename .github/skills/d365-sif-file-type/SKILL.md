---
name: create-sif-file-type
description: >
  Create a new custom file type for the Sunrise Integration Framework (SIF) gateway parsing
  and file creation pipeline. Use when adding a new inbound file format (flat-file, fixed-width,
  text, JSON, etc.) or a new outbound file generator to the SIF gateway. Covers all required
  X++ objects, table extensions, enum registration, and gateway routing updates.
---

# Create SIF File Type — Gateway Parsing and File Creation Pipeline

## Overview

The SIF gateway processes files in two directions: **inbound** (reads an uploaded file, parses it into SIF staging records, then runs DMF import) and **outbound** (reads SIF outbound message records, generates a file, and pushes it to the gateway queue). A custom file type can support inbound only, outbound only, or both. Routing is handled by `parseByDataType()` (file-type-level generic parser) or `parseByEntity()` (entity-specific override), with `parseByEntity()` taking precedence when both are defined.

---

## Scaffolding Process

1. **Gather parameters** — Identify the file type tokens and determine which objects are needed. Load `reference\setup-parameters.md` for the full parameter table, object checklist, and **path verification note**.
2. **Verify model paths** — Reference files use 3PL paths as examples. Confirm the actual model folder and subfolder names for the target integration before creating any files.
3. **Load reference files** — For each step being created, load the relevant reference file.
   Resolve the reference base path using this priority order:
   1. **Repo-scoped** (preferred): `.github/skills/d365-sif-file-type/reference/<filename>` relative to the repository root. Use the `glob` tool with pattern `.github/skills/d365-sif-file-type/reference/*.md` to confirm this path exists before loading.
   2. **User-profile fallback**: If the repo-scoped path does not exist, use:
      - **Windows**: `$env:USERPROFILE\.copilot\skills\d365-sif-file-type\reference\<filename>` — resolve with `Join-Path $env:USERPROFILE ".copilot\skills\d365-sif-file-type\reference"`
      - **Linux/Mac**: `~/.copilot/skills/d365-sif-file-type/reference/<filename>`
   Then use the `view` tool with the full absolute path to read each file.
4. **Create objects** — Follow the XML templates and rules in the reference files exactly.
5. **Register** — Register the new file type in the gateway routing (parseByDataType / parseByEntity).
6. **Validate** — Run `d365-ude-xml-validation` after creating each batch of files.

---

## Step 0 — Parameters

Before writing any code, resolve these values. Load `reference\setup-parameters.md` for the full parameter table and object checklist.

| Token | Meaning | FW example |
|-------|---------|-------------|
| `{FileTypeName}` | Short name for the file type (PascalCase) | `FW` |
| `{Prefix}` | Model prefix | `sun` |
| `{IntCode}` | Integration code (for entity-specific objects) | `3PL` |

---

## Reference Index

Load the reference file for each step before creating that object:

| Step | Object(s) to create | Required? | Reference file |
|------|---------------------|-----------|----------------|
| 1 | File type enum value | Required | `enum-registration.md` |
| 2–3 | EDTs + table extension for parse sequence fields | Inbound optional | `inbound-edts-table-extension.md` |
| 4 | Inbound parse class | Inbound required | `inbound-parse-class.md` |
| 5 | Register in parseByDataType() (Inbound) | Inbound required | `inbound-registration.md` |
| 6 | Abstract outbound processor class | Outbound required | `outbound-processor-class.md` |
| 7 | Concrete outbound processor | Outbound optional | `outbound-concrete-class.md` |
| 8 | Register in parseByDataType() / parseByEntity() (Outbound) | Outbound required | `outbound-registration.md` |
| 9–10 | Interface mappings extension + config table | Optional | `optional-extensions.md` |
| — | Rules + object summary | — | `rules-and-summary.md` |

---

## Universal Rules (Always Apply)

- **Never overwrite shared extension files** — `{Prefix}Class_sunIntGatewayParseService_Extension` and `{Prefix}Class_sunIntOutboundQueueProcessor_Extension` are edited by every integration; always read the current file before adding a `case`.
- **Never replace shared table extensions** — `sunIntGatewayParseSequenceFields.pac.xml` and `sunIntInterfaceMappings.pac.xml` are shared; always add fields inside the existing `<Fields>` block.
- **`parseByEntity()` takes precedence** over `parseByDataType()` — entity-specific routing wins when both match.
- **Always filter parse sequence fields** by `GatewayParseSequenceId == parseSequence.RecId` **and** `{FileTypeName}FieldLength > 0` — length 0 means unconfigured.
- **`subStr` is 1-based** — stored start positions are 0-based, so always add 1 when calling `subStr(_row, startPos + 1, length)`.
- **Every inbound staging record must have** `MessageId`, `MessageDirection`, `MessageType`, `DefinitionGroup`, and `ExecutionId` set — these are mandatory for SIF DMF import.
- **Always populate `gStream`** in `processMessages()` — `createOutboundQueueRecord()` reads it to upload the file.
- **Add `next parseByDataType()` / `next parseByEntity()`** at the top of each CoC method only once — do not add it twice.

Load `reference\rules-and-summary.md` for the complete rules and constraints list and the full object summary.
