# Table: dependencies

**Source:** Azure Functions (NOT D365 AOS)
**`cloud_RoleName`:** `<your-function-app>` and similar

> ⚠️ This table captures outbound HTTP and service calls made by Azure Functions.
> Known external targets will vary by integration — check the `target` field to discover
> what external endpoints your Function Apps are calling.

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the outbound call was made |
| `target` | Destination host and port (e.g. `api.example.com:4443`) |
| `type` | Call type (e.g. `HTTP`) |
| `name` | Operation name (e.g. `POST /api/oauth2/token`) |
| `data` | Full URL |
| `success` | `True` / `False` |
| `resultCode` | HTTP status code or `Faulted` for connection failures |
| `duration` | Call duration in milliseconds |
| `performanceBucket` | Bucketed duration |
| `operation_Id` | Correlation ID — links to parent `requests` record |
| `operation_ParentId` | Parent span ID |
| `cloud_RoleName` | Azure Function app name |
| `cloud_RoleInstance` | Function instance identifier |

## Known Targets

| Target | Description |
|---|---|
| `api.example.com:4443` | External API — OAuth token and data sync |
| `127.0.0.1:43531` | Local settlement service |

> Replace these rows with the actual targets found in your environment by running:
> ```kql
> dependencies | summarize count() by target | order by count_ desc
> ```

## Cross-Table Correlation

Dependencies link to their parent operation via `operation_Id`. However:
- If `operation_ParentId == operation_Id`, the dependency is a **root-level operation** — there is no
  parent `requests` record. This happens with timer-triggered Functions or background authentication loops.
- If `operation_ParentId != operation_Id`, join to `requests` or `traces` on `operation_Id` to find
  the parent Function invocation.

```kql
// Join failing dependencies to their parent Function request
let failingOps = dependencies
| where success == false
| where target !startswith '127.0.0.1'
| where operation_ParentId != operation_Id  // exclude root-level; these have no parent request
| project operation_Id, dep_name = name, resultCode, dep_duration = duration;
requests
| join kind=inner failingOps on operation_Id
| project timestamp, FunctionName = name, dep_name, resultCode, dep_duration, cloud_RoleName
```

## Known Patterns

### OAuth / auth endpoint failures
Some Function Apps authenticate to external APIs via background token-refresh loops. These calls
appear as **root-level operations** (`operation_ParentId == operation_Id`) with no parent request
record. When the auth endpoint is unreachable:
- `resultCode` = `Canceled` (HTTP client timeout, not a server error)
- `duration` can be very high if the Function has a long timeout configured
- Failures can accumulate rapidly during business hours as the Function retries at scale

Use the hourly trend query below to determine if a failure is chronic vs a recent regression.

## Example KQL

### All failing outbound calls
```kql
dependencies
| where success == false
| project timestamp, target, name, resultCode, DurationMs = round(duration, 0), cloud_RoleName
| order by timestamp desc
```

### Failure rate by target
```kql
dependencies
| summarize
    Total   = count(),
    Failures = countif(success == false),
    AvgMs   = round(avg(duration), 0)
    by target, name
| extend FailurePct = round(100.0 * Failures / Total, 1)
| order by Failures desc
```

### Hourly failure trend by target (spot chronic vs regression)
```kql
dependencies
| where timestamp > ago(24h)
| where success == false
| where target !startswith '127.0.0.1'
| summarize Failures = count() by bin(timestamp, 1h), target
| order by timestamp asc
```

### Find root-level dependency failures (no parent Function request)
```kql
dependencies
| where success == false
| where operation_ParentId == operation_Id
| summarize Count = count(), AvgMs = round(avg(duration), 0), LastSeen = max(timestamp) by target, name, resultCode
| order by Count desc
```

### Correlate a failing dependency back to its function invocation
```kql
let opId = "<operation_Id from a dependency>";
union requests, traces, dependencies
| where operation_Id == opId or operation_ParentId == opId
| order by timestamp asc
```
