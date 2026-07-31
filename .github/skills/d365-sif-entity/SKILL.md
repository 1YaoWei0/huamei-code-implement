---
name: create-sif-entity
description: >
  Guide adding a new entity integration to an existing Sunrise Integration Framework (SIF)
  integration type. Covers the four new objects required per entity (message table, staging table,
  data entity view, entity implementation class) plus the two core engine file updates needed to
  wire it in. Handles both outbound (D365→External) and inbound (External→D365) directions.
  Use this skill after the core engine for the integration type already exists (see
  create-sif-integration). Use it whenever adding a new data set — e.g. Vendors, SKUs, POs,
  Invoices — to an established integration.
---

# Create SIF Entity — Per-Entity Integration Objects

## Overview

Each data set exchanged through a SIF integration type is represented by one **entity set**: a
message table, a staging table, a data entity view, and an implementation class. Two existing
core engine files also need updating for every new entity.

This skill covers all four new objects plus the two core engine updates. Use it after the core
engine for the integration type already exists (see `create-sif-integration` skill).

---

## Scaffolding Process

1. **Gather parameters** — Collect all entity tokens and derived names (Step 0). Load `reference\setup-parameters.md`.
2. **Load reference files** — For each step being created, load the relevant reference file.
   Resolve the reference base path using this priority order:
   1. **Repo-scoped** (preferred): `.github/skills/d365-sif-entity/reference/<filename>` relative to the repository root. Use the `glob` tool with pattern `.github/skills/d365-sif-entity/reference/*.md` to confirm this path exists before loading.
   2. **User-profile fallback**: If the repo-scoped path does not exist, use:
      - **Windows**: `$env:USERPROFILE\.copilot\skills\d365-sif-entity\reference\<filename>` — resolve with `Join-Path $env:USERPROFILE ".copilot\skills\d365-sif-entity\reference"`
      - **Linux/Mac**: `~/.copilot/skills/d365-sif-entity/reference/<filename>`
   Then use the `view` tool with the full absolute path to read each file.
3. **Create objects** — Follow the XML templates and rules in the reference files exactly.
4. **Wire up** — Update the core engine message form and direction validator after creating entity objects.
5. **Validate** — Run `d365-ude-xml-validation` after creating each batch of files.
6. **Sync** — Run `d365-ude-sync-local-table` for the new message table and staging table.

---

## Step 0 — Entity Parameters

Before writing any XML, resolve these values. Load `reference\setup-parameters.md` for the full token and derived names tables.

| Token | Description | Example |
|-------|-------------|---------|
| `{Prefix}` | Model short prefix (lowercase) | `sun` |
| `{IntCode}` | Integration code matching core engine | `3PL` |
| `{EntityName}` | Short name for this entity (PascalCase) | `ASNTable` |
| `{IntTicket}` | Ticket/issue number for header comment | `INT-00001` |
| `{Author}` | Developer name for header comment | `Developer Name` |
| `{Date}` | Date for header comment | `MM/DD/YYYY` |
| `{Model}` | Target model folder name | `SunriseIntegrationFramework3PL` |
| `{EnumValue}` | Integration type enum value | `sun3PL` |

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
| 1 | Message table | `message-table.md` |
| 2 | Staging table | `staging-table.md` |
| 3 | Data entity view | `data-entity-view.md` |
| 4 | Entity implementation class (standard) | `entity-class.md` |
| 4c *(alternative)* | Gateway queue outbound entity class | `gateway-queue-entity-class.md` |
| 5–6 | Wire up to core engine (message form + direction validator) | `wire-up.md` |
| 7 | VS project registration | `vs-project.md` |
| — | Creation order + rules | `creation-order.md` |

---

## Universal Rules (Always Apply)

- **Never create duplicate objects** — search for existing message tables/staging tables before creating new ones.
- **Staging table** must have `TableGroup = Staging` and `SaveDataPerCompany = No`.
- **Data entity view** must reference the staging table and set `IsPublic = Yes`.
- **Entity class** must be decorated with `[sunIntEntityAttribute(tableStr(...))]` referencing the staging table.
- **Wire up both core engine files** for every new entity: message form `initFormDataSources()` and direction validator helper switch statement.
- **Validate XML** before compiling using `d365-ude-xml-validation`.
- **Run targeted DB sync** for the new message table and staging table using `d365-ude-sync-local-table`.
- Load `reference\creation-order.md` before starting to understand the full dependency-safe creation sequence and all constraints.

