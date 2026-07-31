# X++ Sales & Purchase Order Patterns — Code Review Checklist

Use this checklist for code that creates, modifies, or posts sales orders and purchase orders in X++.
For AR settlement after invoicing, see `ar-payments.md`. For external integrations, creating orders
through **data entities** (OData/DMF) is usually the right choice over X++ table writes — see
`data-entities.md` and `integration.md`.

---

## Creating Order Headers

### Rules to Enforce (SalesTable shown; PurchTable mirrors it)

- Follow the init chain: `salesTable.initValue()` → set `CustAccount` → `salesTable.initFromCustTable()` → remaining explicit fields → `insert()`, all inside `ttsBegin`/`ttsCommit`. Flag headers built by assigning every field manually — that bypasses customer defaulting (currency, terms, addresses, dimensions).
- `SalesId`/`PurchId` come from the module's number sequence (e.g., `NumberSeq::newGetNum(SalesParameters::numRefSalesId()).num()`) — flag hand-built or hardcoded order numbers.
- Purchase side: set `OrderAccount`, then `purchTable.initFromVendTable()` — same defaulting rationale.
- Validate before insert (`validateWrite()`) and surface failures — flag inserts that ignore validation.
- Financial dimensions on the header should merge customer/vendor defaults, not overwrite them (see `financial-dimensions.md`).

---

## Creating Order Lines

### Rules to Enforce

- **Use `createLine()`** (`SalesLine.createLine(...)` / `PurchLine.createLine(...)`) rather than raw `insert()` — it runs the `initFromSalesTable()`/`initFromInventTable()` chain, price/discount search, markup, and inventory movement creation. Flag `salesLine.insert()` where `createLine()` was intended. Confirmed signatures **[verified in AOT]**:
  - `SalesLine.createLine(boolean _validation = false, boolean _initFromSalesOrderTable = false, boolean _initFromItemOrCategory = false, boolean _calcInventQty = false, boolean _searchMarkup = true, boolean _searchPrice = false, boolean _checkReservation = false, boolean _skipCreditLimitCheck = false, boolean _ignoreSalesTableInventDim = false, boolean _setLineNum = true, boolean _searchAgreementLine = false, SMAServiceOrderTable _smaServiceOrderTable = null, AgreementLineRecId _oldAgreementLineRecId = 0, InventTransId _mcrExchangeInventRefTransId = '', InventRefTransId _interCompanyInventTransId = '')`
  - `PurchLine.createLine(boolean _validation = false, boolean _initFromPurchTable = false, boolean _initFromItemOrCategory = false, boolean _calcInventQty = false, boolean _searchMarkup = true, boolean _searchPrice = false, boolean _ignorePurchTableInventDim = false, boolean _searchAgreementLine = false, boolean _setRemain = true /* Obsolete */, boolean _skipPurchTableUpdate = false, boolean _skipInterCompanyCalcDisc = false)`
- If building lines manually instead, the full chain is on the reviewer: `initValue()`, `initFromSalesTable(salesTable)`, item + `initFromInventTable(...)`, quantities, then price/discount logic — flag manual lines that skip any of these (symptoms: zero prices, missing delivery addresses, missing inventory transactions).
- Inventory dimensions on the line go through `InventDim::findOrCreate()` and `salesLine.InventDimId` (see `warehouse-management.md`) — flag direct `InventDim` inserts.
- Set fields in defaulting order and let `modifiedField()` logic fire where the pattern requires it — flag assignments that fight the defaulting (e.g., setting `SalesQty` after manually computing `LineAmount`).
- Header and all lines belong in **one transaction** — flag a committed header with lines inserted afterwards in separate transactions (partial orders on failure).

---

## Posting Documents (FormLetter Framework)

Document posting goes through the FormLetter framework — never through direct status-field writes.

```xpp
// Confirm a sales order
SalesFormLetter salesFormLetter = SalesFormLetter::construct(DocumentStatus::Confirmation);
salesFormLetter.update(salesTable, systemDateGet(), SalesUpdate::All, AccountOrder::None, NoYes::No, NoYes::No);

// Post a purchase order confirmation
PurchFormLetter purchFormLetter = PurchFormLetter::construct(DocumentStatus::PurchaseOrder);
purchFormLetter.update(purchTable, strFmt("%1", systemDateGet()));
```

### Rules to Enforce

- Use `SalesFormLetter::construct(DocumentStatus::Confirmation | PackingSlip | Invoice)` and `PurchFormLetter::construct(DocumentStatus::PurchaseOrder | PackingSlip | Invoice)` — flag hardcoded posting classes or reimplemented posting logic. Confirmed `update()` signatures **[verified in AOT]**:
  - `SalesFormLetter.update(Common _source, TransDate _transDate = this.transDate(), SalesUpdate _specQty = SalesUpdate::All, AccountOrder _accountOrder = AccountOrder::None, NoYes _proforma = this.salesParmUpdate().Proforma, NoYes _printFormLetter = this.printFormLetter(), NoYes _usePrintManagement = false, NoYes _creditRemaining = this.creditRemaining(), container _packedTmpFrmVirtualList = conNull(), boolean _storno = false, boolean _stornoPhysical = false)`
  - `PurchFormLetter.update(Common _source, Num _number, TransDate _transDate = this.transDate(), PurchUpdate _specQty = PurchUpdate::All, AccountOrder _accountOrder = AccountOrder::None, NoYes _proforma = this.proforma(), NoYes _printFormLetter = this.printFormLetter(), NoYes _usePrintManagement = false, NoYes _creditRemaining = this.creditRemaining(), container _packedTmpFrmVirtualList = conNull(), boolean _runInSandbox = false)` — note the extra required `_number` parameter vs. `SalesFormLetter.update()`.
- **Never write `SalesStatus` / `PurchStatus` / `DocumentStatus` fields directly** — status is owned by the posting framework. Flag any direct assignment.
- Posting from code paths that may run in batch must not depend on dialogs — the FormLetter classes support unattended use; flag interactive prompts in posting flows.
- Check posting results and handle errors — a failed `update()` throws; flag empty catches around posting.
- Bulk posting belongs in batch (`SysOperation`) with one order per unit of work — see `sysoperation-batch.md` for retry/idempotency rules (posting is the canonical non-idempotent operation: guard against double-posting on retry).

---

## Modifying Existing Orders

- Select `forUpdate` in a transaction, modify, call `update()` — standard discipline (`data-access.md`).
- Quantity/price changes on lines should let the line's `modifiedField()` logic recalculate dependent values — flag direct recomputation of amounts alongside field writes.
- Flag edits to orders in a posted/partially-delivered state without checking the document state first — the UI blocks these transitions; code must too.
- Deleting lines: use `delete()` so inventory transactions and markup records are cleaned up — never `doDelete()` on order lines.

---

## Integration Boundary

- **External systems should create orders via data entities** (OData or DMF) — the entities run the same defaulting/validation stack with proper error reporting. Flag new X++ services that hand-build orders for integrations without a reason the entity path can't serve.
- In X++ tests, create orders through the ATL (`data.sales().salesOrders().createDefault()`, `salesOrder.addLine().setItem(item)...`) — see `testing-atl.md`.

---

## Key Rules Summary

1. Header: `initValue()` → account → `initFrom*Table()` → insert, one transaction with its lines, number sequence for the order id.
2. Lines: `createLine()` (or the complete manual init chain) — never bare `insert()`.
3. Posting: FormLetter framework only; never write status fields directly.
4. Posting is not idempotent — batch/retry code must guard against double-posting.
5. Integrations use data entities; tests use ATL.
