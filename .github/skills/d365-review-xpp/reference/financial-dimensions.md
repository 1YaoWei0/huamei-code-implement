# X++ Financial Dimensions — Code Review Checklist

Use this checklist to validate financial dimension handling patterns in D365 F&O code.

---

## Data Model Overview

- `DefaultDimension` on tables (SalesLine, SalesTable, CustTable, InventTable, etc.) is a **RecId foreign key** into `DimensionAttributeValueSet`.
- **Never assign a hardcoded integer or copy a raw RecId** without going through framework APIs. Flag raw RecId assignments to DefaultDimension.
- Default dimension sets are managed by framework classes transparently.

---

## Key Classes

| Class | Purpose |
|---|---|
| `DimensionAttributeValueSetStorage` | Build/read a dimension set in memory; `.save()` to persist |
| `DimensionDefaultFacade` | Static service: merge, compare, replace single value |
| `DimensionAttribute` | Look up a dimension definition by name |
| `DimensionAttributeValue` | Look up/resolve a specific value for a dimension |

---

## Pattern 1 — Build New Dimension Set from Scratch

### Rules to Enforce

- Create `new DimensionAttributeValueSetStorage()`.
- Look up dimension by name: `DimensionAttribute::findByName('BusinessUnit')`. Flag hardcoded RecIds.
- Look up value: `DimensionAttributeValue::findByDimensionAttributeAndValue(dimAttr, 'value', false, true)`.
  - Signature: `(DimensionAttribute _dimensionAttribute, DimensionValue _dimensionValue, boolean _forUpdate = false, boolean _createIfNotFound = false)`.
  - **`_createIfNotFound = true` is the standard pattern** — it creates only the
    `DimensionAttributeValue` link record. The framework validates that the backing entity
    value exists and throws if it doesn't, so it cannot create a dimension value with no
    backing record. Do NOT flag `true` here.
  - **The backing record must exist first** — flag code that passes a display value to the
    framework without ensuring the value exists in the backing table (e.g., querying
    `ProjTable` before resolving a Project dimension), and code that looks up the value in
    a different legal entity than the target transaction.
- Always null-check `dimAttr` and `dimAttrValue` before using. Flag unguarded usage.
- Call `dimStorage.addItem(dimAttrValue)` for each dimension.
- Call `dimStorage.save()` to persist and get the RecId. Flag code that skips `.save()`.

---

## Pattern 2 — Merge Dimensions

### Rules to Enforce

- Use `DimensionDefaultFacade::serviceMergeDefaultDimensions()` for merging.
- **First argument wins** when the same dimension appears in multiple sources. Flag incorrect priority ordering.
- Standard SalesLine merge priority: line dims (highest) → header dims → item dims (lowest).
- Accepts up to 4 `DimensionDefault` arguments.
- Use `serviceMergeValidDefaultDimensions()` to filter out values not valid for the current ledger.
- **Always merge to preserve existing dims** — flag full overwrites unless intentional.

### Correct Pattern

```xpp
salesLine.DefaultDimension = DimensionDefaultFacade::serviceMergeDefaultDimensions(
    salesLine.DefaultDimension,      // highest priority
    salesTable.DefaultDimension,     // header
    inventTable.DefaultDimension);   // lowest priority
```

---

## Pattern 3 — Replace a Single Dimension Value

### Rules to Enforce

- Look up the dimension attribute by name.
- Find the new value via `DimensionAttributeValue::findByDimensionAttributeAndValue()`.
- Create a `DimensionAttributeValueSetStorage`, add the new value, and `.save()`.
- Use `DimensionDefaultFacade::serviceReplaceAttributeValue()` with target, source, and attribute RecId.

---

## Pattern 4 — SalesLine.mergeDimension()

- `SalesLine` exposes `mergeDimension()` which respects locked/fixed dimension constraints.
- Use when merging project dimensions into the line.

---

## Pattern 5 — Setting Dimension on Insert (Event Handler)

### Rules to Enforce

- Use `[DataEventHandler(tableStr(...), DataEventType::Inserting)]` for pre-insert logic.
- Build the custom dimension set with `DimensionAttributeValueSetStorage`.
- **Merge with existing** via `serviceMergeDefaultDimensions(newDim, existingDim)` — custom value wins (first arg).
- Flag code that overwrites `DefaultDimension` without merging (loses inherited dims).

---

## Reading Dimensions Back

### Correct Pattern

```xpp
DimensionAttributeValueSetStorage dimStorage =
    DimensionAttributeValueSetStorage::find(salesLine.DefaultDimension);
DimensionAttribute dimAttr = DimensionAttribute::findByName('Department');
DimensionValue deptValue = dimStorage.getDisplayValueByDimensionAttribute(dimAttr.RecId);
```

- `DimensionAttributeValueSetStorage::find(0)` returns an empty storage object — safe to call.

---

## Ledger Dimensions (Account Combinations)

`DefaultDimension` (unstructured value set, `DimensionAttributeValueSet`) and `LedgerDimension`
(main account + dimensions with account structure applied, `DimensionAttributeValueCombination`)
are **different things backed by different tables** — flag any assignment of one to a field of the
other kind.

### LedgerDimensionFacade APIs

| API | Use |
|---|---|
| `serviceCreateLedgerDimension(_ledgerDimensionId, _dim1..3)` | Combine a default account / existing combination with up to 3 default dimensions |
| `serviceCreateLedgerDimensionForType(_type, ...)` | Same, for other combination types (budget accounts, etc.) |
| `serviceCreateLedgerDimForDefaultDim(_defaultDimension, _ledgerDimensionId)` | Default-dimension values take priority; ledger dimension merged after |
| `serviceLedgerDimensionFromLedgerDims(_dim1..5)` | Build from ledger dimensions only; main account comes from the first |
| `serviceMergeLedgerDimensions(_dim1, _dim2, _type)` | Optimized two-way merge |
| `serviceCreateLedgerDimFromLedgerDim(_ledgerDimension)` | Re-create a historic combination under the **current** account structure |

### Rules to Enforce

- **Never copy a `LedgerDimension` RecId from a posted/historic document onto a new document** without re-validating it — use `serviceCreateLedgerDimFromLedgerDim()` so the current account structure applies. Flag raw copies (posting-time validation errors are the symptom).
- To merge more than the parameter limit, chain calls with the previous result as the **first** argument (preserves first-wins priority).
- Building combinations by inserting into `DimensionAttributeValueCombination` directly is corruption territory — framework APIs only (same rule as `DefaultDimension`).

---

## Key Rules Summary

1. `DefaultDimension` is a **RecId FK** — always use framework APIs. Flag raw integer assignments.
2. **Always merge** with `serviceMergeDefaultDimensions()` unless full override is intentional.
3. **First argument wins** in merge — put higher-priority dimensions first.
4. In `findByDimensionAttributeAndValue()`, the third parameter is `_forUpdate` and the fourth is `_createIfNotFound`; `_createIfNotFound = true` is the standard pattern — flag code that passes an unvalidated display value or a wrong-company lookup, not the `true` flag itself.
5. Call `dimStorage.save()` to persist — returns a `DimensionDefault` RecId.
6. Wrap updates to existing records in `ttsBegin/ttsCommit` with `forUpdate`.
7. `DimensionAttributeValueSetStorage::find(0)` is safe — returns empty storage.
