# X++ SysOperation & Batch Patterns — Code Review Checklist

Use this checklist to validate SysOperation framework usage, batch jobs, and related patterns.

---

## SysOperation Framework (Preferred over RunBaseBatch)

### When to Use

- Button-triggered operations that need a user parameter dialog.
- Operations that must also run as scheduled batch jobs.
- Any operation requiring consistent validation between interactive and programmatic invocation.
- **Flag new code that uses RunBaseBatch instead of SysOperation.**

### Three-Class Structure

| Class | Base | Role |
|---|---|---|
| Controller | `SysOperationServiceController` | Entry point, wires contract to service |
| Contract | (none, decorated) | Holds user parameters; validated on dialog OK |
| Service | `SysOperationServiceBase` | Business logic |

---

## Controller Rules

### Rules to Enforce

- Must extend `SysOperationServiceController`.
- Must have `[SysOperationJournaledParametersAttribute(true)]` to support manual batch task creation. Flag missing attribute.
- **`new()` must wire the service class, method, and default execution mode** — the batch framework invokes the default constructor, so this wiring cannot live in `construct()`. Flag wiring in `construct()` instead of `new()`.
- `construct()` should accept optional `SysOperationExecutionMode` parameter with `Synchronous` as default.
- `main()` must call `parmArgs(_args)` to set the dialog title from the calling menu item's label.
- Provide a `caption()` override for the dialog title.

### Correct Controller Pattern

```xpp
[SysOperationJournaledParametersAttribute(true)]
class MyOpController extends SysOperationServiceController
{
    public void new()
    {
        super(
            classStr(MyOpService),
            methodStr(MyOpService, process),
            SysOperationExecutionMode::Synchronous);
    }

    public static MyOpController construct(
        SysOperationExecutionMode _executionMode = SysOperationExecutionMode::Synchronous)
    {
        MyOpController controller = new MyOpController();
        controller.parmExecutionMode(_executionMode);
        return controller;
    }

    public static void main(Args _args)
    {
        MyOpController controller = MyOpController::construct();
        controller.parmArgs(_args);
        controller.startOperation();
    }
}
```

---

## Data Contract Rules

### Rules to Enforce

- Must have `[DataContractAttribute]` decoration. Flag missing attribute.
- Implement `SysOperationValidatable` for automatic `validate()` on dialog OK. Flag contracts with validation logic in the service instead of the contract.
- Each user-facing parameter needs `[DataMemberAttribute('Name')]`.
- Use `[SysOperationLabelAttribute(literalStr("@LabelId"))]` for dialog labels — always supply a label ID (e.g., `"@OXM_MyLabel"`), never a hardcoded English string. Flag literal English text in this attribute.
- Use `[SysOperationDisplayOrderAttribute('N')]` to control field ordering.
- **All input validation belongs in `validate()`** — do not duplicate in the service.
- `validate()` must return `boolean` and use `checkFailed()` for error messages.
- Optional: `[SysOperationContractProcessingAttribute(classStr(...))]` for custom UI builders.

---

## Service Rules

### Rules to Enforce

- Must extend `SysOperationServiceBase`.
- **Re-run `_contract.validate()` at service entry** so programmatic callers get the same enforcement. Flag services that skip contract validation.
- Use `this.operationProgress()` for progress tracking in long-running operations.
- Flag business logic in the controller — it belongs in the service.

---

## Execution Mode Reference

| Mode | When to Use |
|---|---|
| `Synchronous` | Default. Form must update immediately after operation. |
| `Asynchronous` | Background execution; caller not blocked. |
| `ScheduledBatch` | Places in batch queue; user sees batch job form. |
| `ReliableAsynchronous` | Guaranteed delivery even after server restart. |

Flag `Asynchronous` used where `ScheduledBatch` or `ReliableAsynchronous` would be more appropriate for reliability.

---

## Query Contract Pattern

### Rules to Enforce

- For operations needing a filterable query, store as Base64-encoded string in the contract.
- Derive from `SysOperationQueryDataContractBase` for encoding/decoding helpers.
- Use `[AifQueryTypeAttribute('_encodedQuery', queryStr(...))]` to show the query selector in the dialog. Flag missing attribute.
- Use `[DataMemberAttribute]` to persist the encoded query.
- **After modifying query ranges programmatically, always call `_dataContract.query(query)`** to re-serialize changes. Flag missing re-serialization.

---

## RunBaseBatch (Legacy — Avoid for New Code)

### Rules to Enforce (when reviewing existing code)

- Only acceptable when extending existing `RunBaseBatch` classes.
- **Flag new classes extending RunBaseBatch** — recommend SysOperation instead.
- Must implement `pack()` and `unpack()` with version control:
  - `#define.CurrentVersion(N)` — increment when adding new fields.
  - `#localmacro.CurrentList` — list all serialized fields.
  - `unpack()` must handle version mismatch gracefully with a switch statement.
- `run()` contains main logic.
- `main()` must call `prompt()` before `runOperation()`.

---

## Batch Resilience & Retry

### BatchRetryable (10.0.18+ / PU40+)

New batch classes (both `SysOperationServiceController` and `RunBaseBatch`) should implement
`BatchRetryable` — flag new batch classes that don't:

```xpp
class MyOpController extends SysOperationServiceController implements BatchRetryable
{
    [Wrappable(true), Replaceable(true)]
    public boolean isRetryable()
    {
        return true;
    }
}
```

- Alternative: `this.batchInfo().parmIdempotent(true)` marks the class idempotent (default is false).
- Retryable/idempotent classes are automatically retried by the platform on **SQL transient connection errors** (exponential backoff, 5 seconds up to 5 minutes, platform-governed).
- **`isRetryable() == true` requires idempotent logic** — flag retryable batch classes that send emails, post documents, or call external services without a dedup/checkpoint guard against re-execution from the start.

### Transient Error Propagation

- In a `catch (Exception::TransientSqlConnectionError)`, rethrow with a **bare `throw;`** — flag `throw Exception::Error` (or any new exception) in that catch: the platform only retries when the original `TransientSqlConnectionError` reaches it.

### Task Retry Configuration

- **Maximum retries** (max 5) governs retry on any error or batch-server restart — set programmatically for scheduled tasks via `batchInfo().parmRetriesOnFailure(n)` or `batchHeader.parmRetriesOnFailure(n)`.
- **Runtime tasks (added via `addRuntimeTask()`) are never retried** — the platform forces their retry count to 0. Flag controllers that fire-and-forget runtime tasks doing critical work: the parent task must monitor child task status and requeue failures.

### Batch Hygiene

- No interactive UI in batch code paths — flag `Box::`, dialogs, or prompts reachable when running in batch.
- Guard batch-context APIs: `BatchHeader::getCurrentBatchHeader()` is null when running interactively.
- Keep transactions short and task duration short (target ≤ ~10 minutes per task) — long transactions cause blocking across the batch server.
- Keep task counts sane: more than ~1,000 tasks in one batch job is inefficient; bundle work items per task instead of one task per record.

---

## Batch Task Parallelism

### Rules to Enforce

- Use `BatchHeader::getCurrentBatchHeader()` to get the current batch context.
- Add child tasks via `batchHeader.addRuntimeTask(task, parentTaskRecId)`.
- Call `batchHeader.save()` after adding tasks. Flag missing save.
- Tasks added via `addRuntimeTask()` run in parallel under the same batch job.
- For non-interactive scheduling, use `SysOperationServiceController` with `Asynchronous` or `ScheduledBatch` mode.
