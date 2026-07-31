---
name: create-sif-integration
description: >
  Guide creation of a complete new Sunrise Integration Framework (SIF) integration type from
  scratch, including the core engine: enum extension value, number sequence module, EDT, processing
  task table, base entity class, message processing contract, UI builder, message processing class,
  batch task, controller, message form, entity setup event handler/helper, security privileges,
  menu items, status queries, workspace tiles, and workspace form. Use this skill whenever adding
  a new integration type against the Sunrise Integration Framework.
---

# Create SIF Integration — Core Engine Scaffold

## Overview

This skill scaffolds all **core engine objects** for a new Sunrise Integration Framework (SIF)
integration type. The canonical example is the 3PL (SunriseIntegrationFramework3PL) integration.

Every new integration type requires these objects before any per-entity work can begin. Create
them in the order listed — later objects depend on earlier ones.

---

## Scaffolding Process

1. **Gather parameters** — Collect all integration tokens and derived names (Step 0). Load `reference\setup-parameters.md`.
2. **Load reference files** — For each step being created, load the relevant reference file.
   Resolve the reference base path using this priority order:
   1. **Repo-scoped** (preferred): `.github/skills/d365-sif-integration/reference/<filename>` relative to the repository root. Use the `glob` tool with pattern `.github/skills/d365-sif-integration/reference/*.md` to confirm this path exists before loading.
   2. **User-profile fallback**: If the repo-scoped path does not exist, use:
      - **Windows**: `$env:USERPROFILE\.copilot\skills\d365-sif-integration\reference\<filename>` — resolve with `Join-Path $env:USERPROFILE ".copilot\skills\d365-sif-integration\reference"`
      - **Linux/Mac**: `~/.copilot/skills/d365-sif-integration/reference/<filename>`
   Then use the `view` tool with the full absolute path to read each file.
3. **Create objects** — Follow the XML templates and rules in the reference files exactly.
4. **Validate** — Run `d365-ude-xml-validation` after creating each batch of files.
5. **Sync** — Run `d365-ude-sync-local-table` for the processing task table after all objects are created.

---

## Step 0 — Integration Parameters

Before writing any XML, resolve these values. You will substitute them throughout.
Load `reference\setup-parameters.md` for the full token and derived names tables.

| Token | Description | 3PL Example |
|-------|-------------|------------|
| `{Prefix}` | Model short prefix (lowercase) | `sun` |
| `{IntCode}` | Short integration code (PascalCase) | `3PL` |
| `{EnumValue}` | Enum value name (camelCase with prefix) | `sun3PL` |
| `{EnumLabel}` | Label key for the integration type | `@sunThreePL:ThreePL` |
| `{IntTicket}` | Ticket/issue number for header comment | `INT-00001` |
| `{Author}` | Developer name for header comment | `Developer Name` |
| `{Date}` | Date for header comment | `MM/DD/YYYY` |
| `{Model}` | Target model folder name | `SunriseIntegrationFramework3PL` |
| `{SeqRefLabel}` | Label for number seq reference help | `@sunThreePL:OutboundMsgIdHelpText` |
| `{SeqRefTitle}` | Label for number seq reference title | `@sunThreePL:OutboundMsgId` |
| `{ProcessingCaption}` | Label for controller dialog caption | `@sunThreePL:IntMsgProcessing` |
| `{BatchTaskLevelLabel}` | Label for batch task level description | `@sunThreePL:MsgBatchTaskLevel` |
| `{EntityNameLabel}` | Label for entity name field in contract dialog | `@sunThreePL:IntegrationEntityName` |

All files go in:
```
Metadata\{Model}\{Model}\Ax{ObjectType}\{ObjectName}.xml
```

---

## Reference Index

Load the reference file for each step before creating that object:

| Step | Object(s) to create | Reference file |
|------|---------------------|----------------|
| 0 | Token + derived name tables | `setup-parameters.md` |
| 1–2 | Enum extension value + EDT | `enum-edt.md` |
| 3–4 | Number sequence module + parameters form update | `number-sequence.md` |
| 4b *(optional)* | Integration parameters table | `parameters-table.md` |
| 5 | Processing task table | `processing-task-table.md` |
| 6 | Base entity abstract class | `base-entity-class.md` |
| 7 | Message processing contract | `processing-contract.md` |
| 8 | UI builder class | `ui-builder.md` |
| 9 | Message processing class | `processing-class.md` |
| 10 | Batch task class | `batch-task.md` |
| 11 | Controller class | `controller.md` |
| 12 | Message form class | `message-form.md` |
| 13–14 | Entity setup event handler + helper | `entity-setup.md` |
| 14b *(optional)* | Outbound queue processor | `outbound-queue-processor.md` |
| 15 | Security privileges (5) | `security.md` |
| 16 | Menu items (3) | `menu-items.md` |
| 17–19 | Status queries + workspace tiles + workspace form | `workspace.md` |
| 20 | VS project registration | `vs-project.md` |
| — | Creation order + rules | `creation-order.md` |

---

## Universal Rules (Always Apply)

- **Never duplicate** enum values — search `sunIntIntegrationType.{Prefix}.xml` before adding.
- **Enum extensions are XML-only** — never use AOT overlayering.
- **All security privileges must have labels** — unlabeled privileges block security setup.
- **`doUpdate()` in the batch task** is intentional — do not change to `update()`.
- **The message form delegate subscription is mandatory** — without it the workspace shows no message details.
- **Validate XML** before compiling using `d365-ude-xml-validation`.
- **Run a targeted DB sync** for the new processing task table using `d365-ude-sync-local-table`.
- When adding per-entity objects later, update the **helper's switch statement** and the **message form's `initFormDataSources()` switch** for each new entity.
- Load `reference\creation-order.md` before starting to understand the full dependency-safe creation sequence and all constraints.

