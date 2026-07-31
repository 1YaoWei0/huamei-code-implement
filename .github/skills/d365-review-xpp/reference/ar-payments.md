# X++ AR Payments & Settlement — Code Review Checklist

Use this checklist to validate customer payment journal and settlement patterns in D365 F&O.

---

## Overview

Creating and settling AR payments involves two distinct phases:

| Phase | API | Notes |
|---|---|---|
| 1. Create & post payment journal | `LedgerJournalTable` / `LedgerJournalTrans` / `LedgerJournalCheckPost` | Standard journal framework |
| 2. Settle payment against invoices | `CustTrans::settleTransaction()` | **Modern API** |

---

## Phase 1 — Create and Post a Customer Payment Journal

### Rules to Enforce

**Journal Header:**
- Initialize with `journalTable.JournalName = _journalName` then `journalTable.initFromLedgerJournalName()`.
- Generate journal number: `JournalTableData::newTable(journalTable).nextJournalId()`. Flag hardcoded journal numbers.
- Wrap header + line creation in `ttsBegin/ttsCommit`.

**Journal Line:**
- Call `journalTrans.initValue()` before setting fields.
- Set `AccountType = LedgerJournalACType::Cust` and call `modifiedField(fieldNum(LedgerJournalTrans, AccountType))`.
- Use `LedgerDynamicAccountHelper::getDynamicAccountFromAccountNumber()` for both account and offset dimensions. Flag hardcoded dimension RecIds.
- Call `modifiedField()` after setting `LedgerDimension`, `OffsetAccountType`, and `OffsetLedgerDimension`. Flag missing `modifiedField` calls.
- **Payment = `AmountCurCredit`** on the customer account (reduces AR balance). Flag `AmountCurDebit` for payments.
- Set `OffsetAccountType = LedgerJournalACType::Bank` for bank offset.

**Posting:**
- Use `LedgerJournalCheckPost::newLedgerJournalTable(journalTable, NoYes::Yes)` to post.
- `NoYes::No` validates without posting — use for validation-only scenarios.
- Call `.run()` to execute.

**Retrieving Posted Record:**
- Match by `AccountNum` + `Voucher` + `TransType == LedgerTransType::Payment`.
- Use `firstOnly` in the select.

---

## Phase 2 — Settle Payment Against Invoices

### Critical: settleTransact() is OBSOLETE

- **`CustTrans::settleTransact()` is obsolete** — causes DB blocking under concurrent settlements. **Flag any usage.**
- **Always use `CustTrans::settleTransaction()`** with a unique `SpecTransExecutionContext`.

### Rules to Enforce

- Create context: `SpecTransExecutionContext::newFromSource(custTable)` — generates unique `SpecRecId` per call.
- Create manager: `SpecTransManager::newFromSpec(specCtx.parmSpecContext())`.
- Create parameters: `CustTransSettleTransactionParameters::construct()`.
- **Mark payment and each invoice** using `specMgr.insert(DataAreaId, TableId, RecId, AmountMST, CurrencyCode)`.
- Call `CustTrans::settleTransaction(specCtx, parameters)` to execute.
- **All `specMgr.insert()` calls and `settleTransaction()` must be in the same `ttsBegin/ttsCommit` scope.** Flag settlement logic outside a transaction.

### Partial Settlement

- Pass a reduced `AmountMST` in `specMgr.insert()` for the invoice to settle only a portion.

---

## Finding Open Invoices

### Rules to Enforce

- Filter by `custTrans.TransType == LedgerTransType::Invoice`.
- Filter by `custTrans.Open == CustTransOpen::Yes` for outstanding balances.
- Return as `List(Types::Record)`.
- Flag code that filters open invoices by checking `AmountMST != 0` instead of using `CustTransOpen::Yes`.

---

## Key Rules Summary

1. **`settleTransact()` is obsolete** — always use `settleTransaction()`. Flag any `settleTransact` usage.
2. **`SpecTransExecutionContext::newFromSource(custTable)`** generates unique SpecRecId per call, eliminating blocking.
3. **Payment = `AmountCurCredit`** — credit reduces AR balance.
4. **`ttsBegin/ttsCommit` scope** — settlement marking and execution must be in the same transaction.
5. **`CustTransOpen::Yes`** — correct filter for open invoices.
6. **Flight required in non-prod** — enable `EnableCustTransSettleTransaction` flight.
7. **Auto-settlement** can be enabled in AR Parameters; use programmatic `settleTransaction()` for integrations needing explicit control.
8. **Post-settlement query** — retrieve CustTrans by `AccountNum` + `Voucher` + `TransType == Payment`.
9. **`LedgerJournalCheckPost` with `NoYes::No`** validates without posting.
10. Always call `modifiedField()` after setting account type and dimension fields on journal lines.
