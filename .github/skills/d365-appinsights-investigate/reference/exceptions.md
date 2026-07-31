# Table: exceptions

**Source:** D365 AOS (`cloud_RoleName = 'ServiceFabric'`)
**Role Instances:** `BATCHAOS1`–`BATCHAOS10`, `AOS1`–`AOS10`

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the exception occurred |
| `outerMessage` | The top-level error message — most useful for diagnosis |
| `outerType` | Exception type (e.g. `System.Exception`) |
| `message` | Inner message (often empty in D365) |
| `innermostMessage` | Deepest exception message |
| `severityLevel` | Numeric severity (usually `null` for D365 exceptions) |
| `stack` | Stack trace |
| `details` | JSON array of exception chain details |
| `handledAt` | Where the exception was caught |
| `cloud_RoleName` | `ServiceFabric` for D365 AOS |
| `cloud_RoleInstance` | AOS node (e.g. `BATCHAOS5`, `AOS3`) |
| `user_Id` | D365 username or `-AOS-` for system |
| `session_Id` | Numeric D365 session ID |

## Root Cause: Check `BatchTaskFailure` First

**Before digging into the `exceptions` table, always check `customEvents` for `BatchTaskFailure` events
with the same `activityId`.** The `BatchTaskFailure` event has `ExceptionType`, `ExceptionMessage`, and
`CallStack` in its `customDimensions` — these are the **primary root cause fields** and include X++ source
file names and line numbers for custom classes.

```kql
customEvents
| where name == 'BatchTaskFailure'
| extend cd          = parse_json(customDimensions)
| extend ActivityId  = tostring(cd['activityId'])
| extend ClassName   = tostring(cd['ClassName'])
| extend ExcType     = tostring(cd['ExceptionType'])
| extend CallStack   = tostring(cd['CallStack'])
| where isnotempty(CallStack)
| project timestamp, ClassName, ActivityId, ExcType, CallStack
| order by timestamp desc
```

## When `BatchTaskFailure` CallStack is Shallow — Fallback to `exceptions` Table

Some batch classes catch errors internally before they propagate cleanly to App Insights telemetry.
In these cases the `BatchTaskFailure.CallStack` only shows a shallow framework entry point like
`SKS_EB_RelocationBatch.run():line 65` or `BatchTaskBundle.run()` — not the real error.

**When you see a shallow CallStack, query the `exceptions` table by `activityId` first — the real
infolog error message is almost always there**, recorded with `ClassName == 'Global'`:

```kql
// Step 1: spot a shallow CallStack on BatchTaskFailure
// Step 2: take its activityId and run this:
let aid = "<activityId from BatchTaskFailure>";
exceptions
| where customDimensions has aid
| extend cd        = parse_json(customDimensions)
| extend ActivityId = tostring(cd['activityId'])
| where ActivityId == aid
| project timestamp, outerMessage, cloud_RoleInstance
| order by timestamp asc
```

### `ClassName == 'Global'` means framework-caught

When the `exceptions` table shows `ClassName == 'Global'`, D365 caught the error at the framework
level — the error message in `outerMessage` is the real infolog text (e.g.
`"<ExternalService> error: False / Service Unavailable"`, `"Communications process X failed"`). The originating
X++ class is on the `BatchTaskStart` event for the same `activityId`, not on the exception itself.

### When the `exceptions` table also doesn't help

For a small subset of framework-level failures (e.g. `LedgerPostBatchTaskBundle`), the error is
swallowed entirely before reaching App Insights:

- The `exceptions` table shows only tts rollback cascade messages:
  `"Update has been canceled because of an error."`, `"Posting has been canceled."`
- These are not the root cause — they are triggered by the rollback, not the original error.
- In this specific case, the actual diagnostic message is in the **D365 infolog** only:
  D365 → Batch Jobs → History → Infolog.

> **Decision tree for a batch failure:**
> 1. Check `BatchTaskFailure.CallStack` — actionable for custom classes
> 2. If shallow → query `exceptions` by `activityId` and look for `ClassName == 'Global'` rows
> 3. If only cascade messages → go to D365 Batch Job History → Infolog

## `details` Field Format

The `details` field is a JSON array of exception chain entries:
```json
[{"outerId": "0", "message": "...", "type": "...", "id": "12345678"}]
```
- `outerId: "0"` — no parent exception; this is a leaf (root) exception in the chain
- `outerId: "<non-zero>"` — this exception was caused by another; the number references the parent `id`

When `details` has multiple entries with non-zero `outerId` values, you can reconstruct the full
exception chain. A single entry with `outerId: "0"` means the message IS the root cause.

## D365 customDimensions

| Key | Description |
|---|---|
| `ExecutionMode` | `Batch` or `Interactive` |
| `LegalEntity` | Company (e.g. `1001`, `dat`) |
| `BatchJobId` | Batch job record ID |
| `BatchJobCaption` | Batch job name |
| `ClassName` | X++ class that threw the exception |
| `MethodName` | X++ method name where the exception originated |
| `CallStack` | Call stack at the point of the exception |
| `activityId` | Correlates to customEvents for the same task |
| `UserGuid` | D365 user GUID |
| `environmentId` | D365 environment GUID |
| `aadTenantId` | Azure AD tenant GUID |

## Example KQL

### Batch errors in the last hour
```kql
exceptions
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| extend JobId  = tostring(parse_json(customDimensions)['BatchJobId'])
| where Origin == 'Batch'
| project timestamp, outerMessage, JobId, cloud_RoleInstance
| order by timestamp desc
```

### Interactive errors for a specific user
```kql
exceptions
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Interactive' and user_Id == '<username>'
| project timestamp, outerMessage, cloud_RoleInstance
| order by timestamp desc
```

### Most frequent error messages today
```kql
exceptions
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| summarize Count = count() by outerMessage, Origin
| order by Count desc
```
