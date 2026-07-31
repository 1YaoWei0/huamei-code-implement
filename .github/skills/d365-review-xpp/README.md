# X++ Code Review Skill for D365 F&O

A comprehensive, modular code review skill for the **GitHub Copilot CLI** that validates X++ code against D365 Finance & Operations best practices, syntax rules, and design patterns.

---

## What This Skill Does

When you ask the GitHub Copilot CLI to review X++ code — whether in a pull request, a file, or pasted into conversation — this skill automatically activates and checks the code against **300+ rules** organized across 21 domain-specific reference guides. The skill loads only the references relevant to the code under review, keeping context usage efficient.

Every finding is reported with a severity level (`critical`, `high`, `medium`, `low`, `suggestion`), the specific rule violated, and a concrete fix recommendation.

### Example Usage

```
Review this X++ class for best practices
```

```
Check my pull request for D365 F&O coding issues
```

```
Validate this table extension against D365 F&O standards
```

The skill identifies which domains the code touches (e.g., data access, table patterns, forms), loads the relevant reference files, and produces a structured review.

---

## Coverage Areas

| Domain | Reference File | What It Checks |
|---|---|---|
| **Language Fundamentals** | `language-fundamentals.md` | Variables, `const`/`readonly`, casting (`as`/`is`), operators, arrays, containers, control flow |
| **OOP Patterns** | `oop-patterns.md` | Class structure, construction pattern, interfaces, inheritance, `super()`, extensions/CoC, attributes |
| **Extensibility** | `extensibility.md` | CoC deep rules (unconditional `next`, `Wrappable`/`Hookable`), form-nested extensions, table/form/control event handlers, pre/post handlers, extension display methods |
| **Data Access** | `data-access.md` | SELECT, `firstOnly`/`forUpdate`, transactions, concurrency (OCC/pessimistic), set-based DML, exception handling, retry patterns |
| **SysDa API** | `sysda.md` | Code-built select/DML via `SysDaQueryObject` and the fluent builder, expression trees, `IN` filtering, no-compile-time-checking review rules |
| **Performance & Caching** | `performance-caching.md` | `CacheLookup` levels, `RecordViewCache`, `SysGlobalObjectCache`, display method caching, InMemory vs TempDB temp tables, query tuning |
| **Data Entities** | `data-entities.md` | Entity authoring: natural keys, data source joins, computed vs virtual fields, `postLoad` avoidance, method overrides, DMF staging behavior |
| **Views & Maps** | `views-maps.md` | Read-only AOT views, computed view columns (`SysComputedColumn`, sync-time evaluation), table map field/method mapping risks, map extensions |
| **Table Patterns** | `table-patterns.md` | Table method overrides, `find()`, `display`, `initFrom*()`, number sequences, event handlers, delegates, UnitOfWork |
| **SysOperation & Batch** | `sysoperation-batch.md` | SysOperation 3-class structure, contracts, execution modes, query contracts, `BatchRetryable`, RunBaseBatch (legacy), batch parallelism |
| **Workflow** | `workflow.md` | Workflow types, document classes, `canSubmitToWorkflow`, submission managers, workflow event handlers, async runtime behavior |
| **Security** | `security.md` | Role/Duty/Privilege hierarchy, programmatic checks, XDS row-level security, `curUserId()` anti-pattern |
| **Integration** | `integration.md` | Custom services, OData entities, ER, DMF/DIXF, recurring integration REST API, HttpClient, business events, feature management, SSRS reporting |
| **Form Development** | `form-development.md` | Form patterns, layout properties, filtering (QueryFilter vs QueryRange), messaging, Action Panes, lookups |
| **Financial Dimensions** | `financial-dimensions.md` | `DefaultDimension` handling, dimension merge/replace, `DimensionAttributeValueSetStorage`, `LedgerDimensionFacade` account combinations |
| **Global Address Book** | `global-address-book.md` | DirParty framework, party/customer/vendor master data, date-effective postal addresses, contact info views, address purposes |
| **Sales & Purchase Orders** | `sales-purchase-orders.md` | Header/line creation init chains, `createLine()`, FormLetter posting, status-field discipline, integration boundary |
| **AR Payments** | `ar-payments.md` | Payment journal creation/posting, `settleTransaction()` (not obsolete `settleTransact()`), open invoice queries |
| **Warehouse Management** | `warehouse-management.md` | `InventDim` immutability/`findOrCreate`, WHS mobile device flows, ProcessGuide framework, pass-key session state |
| **Localization & Date/Time** | `localization-datetime.md` | Label usage, string composition, `systemDateGet()` vs `today()`, UTC storage, timezone conversion, culture-safe formatting |
| **Testing** | `testing-atl.md` | SysTest framework, Acceptance Test Library (ATL) navigation/entities/creators, fluent setter ordering, test structure |

---

## Installation

There are two placement options. The skill's reference-path resolution tries the **repo-scoped** location first, then falls back to the user-profile location.

### Option 1 — Repo-Scoped (Recommended for Team Repositories)

Commit the `d365-review-xpp/` folder under `.github/skills/` in the target repository. The skill is then version-controlled alongside the codebase and shared automatically with everyone who clones the repo — no per-developer installation required.

```
<repo-root>/
└── .github/
    └── skills/
        └── d365-review-xpp/
            ├── SKILL.md
            ├── README.md
            └── reference/
```

**Windows (from repo root):**
```powershell
New-Item -ItemType Directory -Force ".github\skills"
Copy-Item -Recurse .\d365-review-xpp ".github\skills\d365-review-xpp"
```

**Linux/Mac (from repo root):**
```bash
mkdir -p .github/skills
cp -r d365-review-xpp .github/skills/d365-review-xpp
```

Commit and push. The skill activates for anyone working in that repository.

### Option 2 — User-Profile (Personal — All Repositories)

Copy the entire `d365-review-xpp/` folder into your user-level Copilot skills directory. This makes the skill available across all repositories on your machine.

**Windows:**
```powershell
Copy-Item -Recurse .\d365-review-xpp "$env:USERPROFILE\.copilot\skills\d365-review-xpp"
```

**Linux/Mac:**
```bash
cp -r d365-review-xpp ~/.copilot/skills/d365-review-xpp
```

| Platform | Location |
|---|---|
| Windows | `%USERPROFILE%\.copilot\skills\d365-review-xpp\` |
| Linux/Mac | `~/.copilot/skills/d365-review-xpp/` |

After placement, the skill will appear automatically in the Copilot CLI's available skills list and activate whenever you ask to review X++ code.

---

## File Structure

```
d365-review-xpp/
├── SKILL.md                           # Core skill (~110 lines, loads on activation)
├── README.md                          # This file
└── reference/                         # On-demand loaded guides
    ├── language-fundamentals.md       # Variables, types, casting, operators
    ├── oop-patterns.md                # Classes, construction, inheritance, CoC
    ├── extensibility.md               # CoC deep rules, event handlers, extensions
    ├── data-access.md                 # SELECT, transactions, DML, exceptions
    ├── sysda.md                       # SysDa code-built select/DML statements
    ├── performance-caching.md         # Caching, temp tables, query tuning
    ├── data-entities.md               # Entity authoring, staging, overrides
    ├── views-maps.md                  # AOT views, computed columns, table maps
    ├── table-patterns.md              # Table methods, events, number sequences
    ├── sysoperation-batch.md          # SysOperation framework, batch jobs
    ├── workflow.md                    # Workflow types, submission, handlers
    ├── security.md                    # Roles, duties, privileges, XDS
    ├── integration.md                 # Services, OData, DMF, ER, HttpClient
    ├── form-development.md            # Form patterns, layout, filtering, UI
    ├── financial-dimensions.md        # DefaultDimension, LedgerDimension
    ├── global-address-book.md         # DirParty, addresses, contact info
    ├── sales-purchase-orders.md       # Order creation, FormLetter posting
    ├── ar-payments.md                 # Payment journals, settlement
    ├── warehouse-management.md        # InventDim, WHS ProcessGuide flows
    ├── localization-datetime.md       # Labels, dates, time zones, formatting
    └── testing-atl.md                 # SysTest framework, ATL patterns
```

---

## How Progressive Disclosure Works

1. **SKILL.md** (~110 lines) loads when the skill activates. It contains the review process, severity definitions, output format, universal rules, and the reference index.
2. **Reference files** load only when the code under review touches that domain. Reviewing a table method only loads `table-patterns.md`, not all 21 files.
3. This keeps context usage minimal — a typical review loads SKILL.md + 1–3 reference files.

---

## Severity Levels

| Level | Meaning |
|---|---|
| **critical** | Runtime failure, data corruption, or security vulnerability. Must fix. |
| **high** | Bypasses framework, breaks extensibility, or causes performance degradation. Should fix. |
| **medium** | Violates best practice or convention. Fix recommended. |
| **low** | Style or naming issue. Fix when convenient. |
| **suggestion** | Alternative approach worth considering. |

---

## Key Rules Always Enforced

These rules apply to every X++ review regardless of domain:

- **Use compile-time functions** (`tableStr()`, `fieldNum()`, `classStr()`, etc.) — never hardcode metadata as strings or integers.
- **No overlayering** — all customization via extensions or Chain of Command.
- **Transaction discipline** — all DML inside `ttsBegin`/`ttsCommit`, `forUpdate` before update/delete.
- **Set-based DML** preferred over row-by-row loops for bulk operations.
- **Parameter naming** — prefix with `_` (e.g., `_custAccount`).
- **XML doc comments** on all public methods.

---

## Customization

This skill is generic and works with any D365 F&O project. To customize for your team:

- Add project-specific naming prefixes to the naming convention sections.
- Add additional reference files for domain-specific patterns (e.g., `reference/retail-pos.md` or `reference/project-accounting.md`).
- Update the reference index in `SKILL.md` to point to new files.

---

## Requirements

- **GitHub Copilot CLI** with skills support.
- No external dependencies, scripts, or API keys required.
- Works with any D365 F&O codebase — not tied to a specific repository.
