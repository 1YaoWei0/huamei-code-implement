# X++ Testing (SysTest / ATL) — Code Review Checklist

Use this checklist when reviewing X++ unit and scenario tests built on the SysTest framework and the
Acceptance Test Library (ATL).

---

## SysTest Framework Basics

- Test classes extend `SysTestCase`; test methods carry `[SysTestMethod]` (or a `test` name prefix). Flag test methods missing both — they won't be discovered.
- The project must build before tests appear in Test Explorer — a "missing" test is usually an unbuilt project.
- Use SysTest filtering attributes to categorize suites when the module has many tests.

---

## Test Structure

### Rules to Enforce

- Structure each test as **Given / When / Then** (setup → action → assertion), visibly separated. Flag tests that interleave setup and assertions.
- One behavior per test — flag tests asserting several unrelated outcomes (failure diagnosis becomes guesswork).
- **Tests must be order-independent** — flag tests that rely on data created by another test method.
- Assertions must state what failed: use the assert overloads with messages for non-obvious checks.

---

## ATL Usage Rules

### Navigation and Data Setup

- Start from the root navigation object: `AtlDataRootNode` (conventionally named `data`), navigating `data.module().entity().testDataMethod()` — flag direct table inserts for data ATL can create.
- For a domain with many tests, create a base class holding navigation shortcuts (e.g., an `AtlWHSTestCase` exposing `whs`, `invent`, `items`) — flag repeated long navigation chains across a test class.
- Use `var` with inline initialization for test data variables (per ATL best practices).

### Entities, Creators, Commands

- Follow ATL naming: `AtlEntity<Module><Entity>` (UI names, e.g. `SalesOrder`, not `SalesTable`), `AtlCreator<Module><Entity>`, fluent setters named `set<Property>`.
- **Pass entities/records to methods, not IDs**: `salesOrder.addLine().setItem(item)` — flag `.setItemId(item.ItemId)` style when an entity overload exists.
- **Fluent setter order matters** — defaulting fires at each setter call (e.g., `setUnitPrice` after `setAmount` recomputes the amount). Review chains where a later setter's defaulting can overwrite an earlier explicit value.
- Prefer an entity class when create/update is straightforward; use a creator class when construction spans many tables (e.g., released products) — don't demand both.
- Custom ATL entities generated via the Code generation wizard should override `setMainRecordField` to call `modifiedField(_fieldId)` so table defaulting logic fires — flag generated entities missing this when field dependencies matter.

### Assertions

- Use ATL **queries** to find entities (`transferOrder.lines().withItem(item).single()`) and **specifications** to describe expected end state — flag hand-rolled `while select` verification loops where a query/spec exists.

---

## What to Test

- New business logic classes (SysOperation services, posting logic, calculations) should come with tests exercising the service layer directly — not through forms.
- Bug fixes should include a regression test reproducing the original defect.
- Don't test the framework: flag tests that only verify `insert()` stored a record or that a parm method returns what was set.

---

## Key Rules Summary

1. `SysTestCase` + `[SysTestMethod]`; Given/When/Then; one behavior per test; order-independent.
2. ATL navigation and entities for data setup — no raw table inserts where ATL coverage exists.
3. Entities over IDs in method arguments; watch fluent setter ordering (defaulting fires per call).
4. Queries/specifications for verification; regression test with every bug fix.
