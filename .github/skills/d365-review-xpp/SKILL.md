---
name: d365-review-xpp
description: >
  Review X++ code for D365 Finance & Operations against best practices and syntax rules. Use this skill
  whenever reviewing, writing, or discussing X++ code — including classes, extensions/CoC, event handlers,
  table methods, views, table maps, data access, performance and caching, data entities, forms, integrations,
  batch jobs, workflow, financial dimensions, security, party/address data (GAB), sales and purchase orders,
  AR payments, inventory/warehouse (WHS), localization, or X++ tests. Also use when the user
  asks to check, validate, audit, or improve X++ code quality, or when reviewing pull requests that
  contain .xpp files or D365 F&O customizations.
---

# X++ Code Review for D365 F&O

Perform structured code reviews of X++ code against D365 Finance & Operations best practices.

## Review Process

1. **Identify scope** — Determine which areas of the code to review.
2. **Load reference** — Read the relevant reference file(s) for the code under review.
   Resolve the reference base path using this priority order:
   1. **Repo-scoped** (preferred): `.github/skills/d365-review-xpp/reference/<filename>` relative to the repository root. Use the `glob` tool with pattern `.github/skills/d365-review-xpp/reference/*.md` to confirm this path exists before loading.
   2. **User-profile fallback**: If the repo-scoped path does not exist, use:
      - **Windows**: `$env:USERPROFILE\.copilot\skills\d365-review-xpp\reference\<filename>` — resolve with `Join-Path $env:USERPROFILE ".copilot\skills\d365-review-xpp\reference"`
      - **Linux/Mac**: `~/.copilot/skills/d365-review-xpp/reference/<filename>`
   Then use the `view` tool with the full absolute path to read each file.
3. **Analyze** — Check code against the rules in the loaded reference(s).
4. **Report** — Present findings with severity, location, rule violated, and suggested fix.

## Reference Index

Load ONLY the reference files relevant to the code under review:

| Code touches... | Reference file |
|---|---|
| Variables, types, casting, operators, arrays, containers, control flow | `language-fundamentals.md` |
| Classes, constructors, interfaces, inheritance, extensions, CoC | `oop-patterns.md` |
| CoC wrappers, event handlers, form/table/entity extensions, pre/post handlers | `extensibility.md` |
| SELECT, transactions, DML, concurrency, exception handling | `data-access.md` |
| SysDa classes (SysDaQueryObject, code-built select/DML statements) | `sysda.md` |
| Caching (CacheLookup, SysGlobalObjectCache), temp tables, query tuning | `performance-caching.md` |
| Data entity authoring, staging, computed/virtual fields, entity overrides | `data-entities.md` |
| AOT views, computed view columns, table maps | `views-maps.md` |
| Table methods, find(), events, delegates, number sequences | `table-patterns.md` |
| SysOperation, batch jobs, contracts, RunBaseBatch | `sysoperation-batch.md` |
| Workflow types, document classes, submission, workflow event handlers | `workflow.md` |
| Security roles, duties, privileges, XDS policies | `security.md` |
| Services, OData, DMF, ER, recurring integration, HttpClient, business events, feature flags | `integration.md` |
| Forms, patterns, layout, filtering, messaging, Action Panes | `form-development.md` |
| DefaultDimension, LedgerDimension, dimension merge/replace/read | `financial-dimensions.md` |
| Parties, customers/vendors master data, addresses, contact info (DirParty/GAB) | `global-address-book.md` |
| Sales/purchase order creation, order lines, FormLetter posting | `sales-purchase-orders.md` |
| Customer payments, journals, settlement, CustTrans | `ar-payments.md` |
| InventDim, WHS mobile device flows, ProcessGuide | `warehouse-management.md` |
| Labels, strings, dates, time zones, formatting | `localization-datetime.md` |
| Unit tests, SysTest, Acceptance Test Library (ATL) | `testing-atl.md` |

## Severity Levels

Use these severity labels for every finding:

- **critical** — Will cause runtime failure, data corruption, or security vulnerability. Must fix.
- **high** — Bypasses framework, breaks extensibility, or causes performance degradation. Should fix.
- **medium** — Violates best practice or convention. Fix recommended.
- **low** — Style or naming issue. Fix when convenient.
- **suggestion** — Alternative approach worth considering.

## Output Format

Present each finding as:

```
[SEVERITY] file:line — Brief description
  Rule: Which rule is violated
  Fix: What to do instead
```

Group findings by file, then by severity (critical first).

## Universal Rules (Always Apply)

These rules apply to ALL X++ code regardless of domain:

### Compile-Time Functions
- Use `tableStr()`, `tableNum()`, `fieldStr()`, `fieldNum()`, `classStr()`, `methodStr()`,
  `extendedTypeNum()`, `enumStr()`, `formStr()`, `menuItemDisplayStr()`, etc.
- NEVER hardcode table/field/class names as strings or IDs as integers.
- Arguments must be literal identifiers (not quoted strings, not variables).

### Naming Conventions
- Parameters: prefix with `_` (e.g., `_custAccount`)
- Local variables: camelCase, no prefix
- Class fields: camelCase, no prefix
- Extension classes: `TargetClass_Extension` suffix
- Static methods: `ClassName::methodName()`

### Documentation
- Add XML doc comments (`/// <summary>`) to all public methods.
- Use `[SysObsolete("msg", true/false)]` for deprecated methods.

### No Overlayering
- D365 cloud does not support overlayering.
- ALL customization must use extensions or Chain of Command.
- Flag any code pattern that modifies base objects directly.

### Transaction Discipline
- ALL insert/update/delete operations must be inside `ttsBegin`/`ttsCommit`.
- `forUpdate` required before `.update()` or `.delete()`.
- `throw` inside a transaction automatically aborts — no explicit `ttsAbort` needed before `throw`.

### Performance
- Prefer set-based DML (`insert_recordset`, `update_recordset`, `delete_from`) over row-by-row loops.
- Use `firstOnly` on any select where only one record is needed.
- Use `exists join` / `notexists join` to check existence rather than fetching full records.
