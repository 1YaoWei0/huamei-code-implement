# X++ Data Access Patterns — Code Review Checklist

Use this checklist to validate proper data access, transactions, concurrency, and exception handling in X++ code.

---

## SELECT Statements

### Rules to Enforce

- Always use a **typed table buffer variable** — flag untyped or Common-typed selects unless intentional.
- `select` fetches **ONE record** by default — use `while select` for multiple records. Flag code that expects multiple records from a bare `select`.
- **Always check that a record was found** before accessing fields: `if (custTable) { ... }`. Flag unguarded field access after select.
- Use `firstOnly` when only the first matching record is needed (faster — allocates buffer, not iterator).
- **Without `order by`, the returned record is unpredictable** — flag selects that depend on ordering without specifying it.
- Use the `in` keyword instead of chained `||` conditions for set membership.
- Avoid `forceLiterals` — exposes SQL injection risk. Use `forcePlaceholders` (default for non-join queries). Flag `forceLiterals` usage.
- Use `index hint` sparingly — only when there is no dynamic `where` clause and benefit is verified. Must call `tableName.allowIndexHint(true)` first.

### Common Keywords Reference

| Keyword | Purpose |
|---|---|
| `firstOnly` | Return only the first row |
| `forUpdate` | Lock record for update/delete |
| `crossCompany` | Query across all authorized companies |
| `exists join` | Filter: match exists in joined table |
| `notexists join` | Filter: no match in joined table |
| `outer join` | Left outer join |
| `reverse` | Return in reverse order |

---

## Transactions (ttsBegin / ttsCommit)

### Rules to Enforce

- **Wrap ALL insert/update/delete operations** in `ttsBegin` / `ttsCommit`. Flag DML outside a transaction scope.
- **Select with `forUpdate` before `.update()` or `.delete()`**. Flag update/delete without prior forUpdate.
- Use `ttsAbort` (or `throw`) in catch blocks to roll back. `throw` automatically aborts the current transaction.
- The `ttsLevel` check: update/delete must occur in the **same transaction scope** as the `forUpdate` select.

---

## Concurrency Models

### Rules to Enforce

- **Optimistic (OCC)**: Lock placed at `update()` / `delete()` time. Best for read-heavy, low contention.
- **Pessimistic**: Lock placed at `select forUpdate` time. Best for high-contention, multi-thread batches.
- OCC compares `recVersion` at update time — if another process updated since read, `Exception::UpdateConflict` is thrown.
- **`forUpdate` outside-transaction pitfall**: The following pattern fails with pessimistic locking:
  ```xpp
  // RISKY — forUpdate is outside ttsBegin
  while select forUpdate myTable
  {
      ttsBegin;
      myTable.update();
      ttsCommit;
  }
  ```
  Fix with `reread()` inside transaction or wrap entire loop in one transaction.

---

## DML Operation Selection

### Flag incorrect DML method choices:

| Scenario | Correct Method |
|---|---|
| Single record insert | `insert()` |
| Single record update | `update()` |
| Single record delete | `delete()` |
| Bulk insert (table-to-table) | `insert_recordset` |
| Bulk insert (in-memory pre-processing) | `RecordInsertList.insertDatabase()` |
| Bulk update | `update_recordset` |
| Bulk delete | `delete_from` |
| Delete with join condition | Loop + `delete_from` inside |
| Delete orphan records | `delete_from` with `notexists join` |

---

## Set-Based Operations

### insert_recordset Rules

- Field lists must be **type-compatible in matching order**.
- **Literals cannot be used as source values** — use variables. Flag literal values in insert_recordset.
- `DuplicateKeyException` cannot be caught from `insert_recordset` **[confirmed]** — `insert_recordset` compiles to a direct set-based SQL `INSERT`, so a SQL duplicate-key error is not mapped to a catchable X++ exception the way a row-by-row `insert()` is. Pre-filter with a `notexists join` instead of wrapping `insert_recordset` in try/catch.

### update_recordset Rules

- Does **NOT require `forUpdate`**.
- Falls back to row-by-row if `update()` is overridden on the table.

### delete_from Rules

- Direct `join` is NOT supported — use `notexists join`, `exists join`, or a loop workaround. Flag direct join in delete_from.
- Falls back to row-by-row if `delete()` is overridden on the table.

### Avoid These Methods

- **`doInsert()`** — bypasses all event handlers, CoC, and `insert()`. Flag usage.
- **`doUpdate()`** — bypasses all event handlers, CoC, and `update()`. Flag usage.
- **`doDelete()`** — bypasses all event handlers, CoC, and `delete()`. Flag usage (unless inside an override as equivalent of `super()`).

### Automatic Fallback to Row-by-Row

Set-based operations fall back automatically when: table's insert/update/delete is overridden, table is temporary, table uses whole-table caching, delete actions defined, database log enabled, alerts set up, or `ValidTimeStateFieldType` is not `None`.

**Critical:** When fallback occurs, all `skip*` settings (`skipDeleteActions`, `skipDatabaseLog`, `skipDataMethods`, `skipEvents`) are **completely ignored**.

---

## Exception Handling

### Exception Types Reference

| Exception | Notes |
|---|---|
| `Exception::Error` | General runtime error; aborts current transaction |
| `Exception::Deadlock` | Cannot be caught inside a transaction |
| `Exception::UpdateConflict` | OCC conflict — safe to retry |
| `Exception::DuplicateKeyException` | Duplicate key on insert — safe to retry |
| `Exception::CLRError` | .NET exception — NOT displayed in Infolog automatically |
| `Exception::TransientSqlConnectionError` | Transient DB issue — use sleep before retry |

### Rules to Enforce

- `throw` inside a transaction automatically calls `ttsAbort`. Flag explicit `ttsAbort` before `throw` (redundant).
- `Exception::Deadlock` causes implicit `ttsAbort` and **cannot be caught inside a transaction**. Flag internal catch.
- For `Exception::CLRError`: use `CLRInterop::getLastException()` to retrieve the .NET exception. Flag CLRError catches without this call.
- `retry` erases the Infolog and restarts the `try` block.
- Use bare `throw;` (rethrow) to propagate the original exception with full context. Flag `throw Exception::Error;` when rethrow is intended.
- **Never throw `Exception::Error` directly** — use `throw Global::error("msg")` so the message appears in the Infolog.
- Use `Global::exceptionTextFallThrough()` in intentionally empty catch blocks.
- **`finally` clause** is supported — always executes when control leaves the try block.

### UpdateConflict / DuplicateKey Retry Pattern

Flag retry patterns that don't follow this structure:

1. Use `#OCCRetryCount` macro for standard retry count.
2. Check `appl.ttsLevel()` before retrying — if still inside a transaction, re-throw.
3. Check `xSession::currentRetryCount() >= #RetryNum` before retry.
4. For `TransientSqlConnectionError`, include `sleep()` backoff before retry.

### .NET Exception Catching

Flag .NET interop code that doesn't explicitly catch `Exception::CLRError` and surface the error via `CLRInterop::getLastException()`.

---

## Dynamic Queries (Query Framework and SysDa)

### Query / QueryBuild* Rules

- Build dynamic queries with `Query` / `QueryBuildDataSource` / `QueryBuildRange` / `QueryBuildFieldList`; run via `QueryRun`.
- Use `SysQuery::findOrCreateRange(dataSource, fieldNum(...))` — flag `addRange` calls that stack duplicate ranges on repeated execution.
- **Escape range values** with `SysQuery::value(x)` (and `SysQuery::valueEmptyString()` / `valueNot(...)` helpers) — raw user input in a range value is both a correctness bug (commas, parentheses are range syntax) and an injection-style risk. Flag unescaped values.
- Use compile-time functions for tables/fields (`tableNum`, `fieldNum`) in query construction — same rule as everywhere.

### SysDa API

For code-built statements where a form isn't involved, prefer **SysDa** over `QueryRun` — it wraps
compiler-generated data access with no added overhead but performs **no compile-time checking**.
See `sysda.md` for the dedicated SysDa checklist (select/DML patterns, expressions, and review rules).

### Direct SQL

- If direct SQL is unavoidable, use `executeQueryWithParameters` with parameter placeholders — flag string-concatenated SQL (injection).

### Statement Timeouts

- SQL statements time out at ~30 minutes in interactive sessions and ~3 hours in non-interactive (batch/OData) sessions, throwing `Exception::Timeout` (retryable via `retry`, but not catchable inside a transaction). Long-running statements that approach these limits belong in batch with set-based logic — flag interactive code paths running unbounded volume work.
