---
name: d365-appinsights-investigate
description: >
  Guide for ad-hoc investigation and troubleshooting of Dynamics 365 telemetry in Application
  Insights. Covers table schemas, D365-specific customDimensions, correlation patterns, and
  example KQL snippets. Use this skill when a user wants to explore telemetry, diagnose an issue,
  trace an error, investigate a user session, or understand what data is available — as opposed to
  running a pre-built report (see d365-appinsights-reports for that).
---

# D365 App Insights — Investigation Guide

## Overview

This Application Insights resource receives telemetry from **multiple sources**. This skill focuses
exclusively on **D365 AOS telemetry**. Always filter by `cloud_RoleName` to ensure you're looking
at D365 data and not noise from other applications sharing this resource.

| Source | `cloud_RoleName` | Tables Used | In Scope |
|---|---|---|---|
| **D365 AOS (ServiceFabric)** | `ServiceFabric` | `exceptions`, `customEvents`, `pageViews` | ✅ Yes |
| **Azure Functions** | `<your-function-app>` and similar | `requests`, `traces`, `dependencies` | ❌ No — separate concern |

> `requests`, `traces`, and `dependencies` in this workspace typically contain Azure Functions
> telemetry from third-party integrations, not D365 AOS. This can be verified by summarising
> `cloud_RoleName` values — zero `ServiceFabric` entries should exist in those tables. Per the
> [D365 telemetry documentation](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/monitoring-telemetry/monitoring-available-telemetry),
> D365 AOS writes exclusively to `exceptions`, `customEvents`, and `pageViews`.
>
> If another integration is added to this App Insights resource in future, re-run the verification
> query below to check for new `cloud_RoleName` values.

**For all D365 queries, add this filter to exclude non-D365 noise:**
```kql
| where cloud_RoleName == 'ServiceFabric'
```

**Verification query — re-run if the environment changes:**
```kql
union requests, traces, dependencies
| where timestamp > ago(7d)
| summarize Count = count() by cloud_RoleName
| order by Count desc
```

---

## Prerequisites Check (First Use Only)

Before running any queries, verify that the Azure CLI is authenticated:

```powershell
$azAccount = az account show 2>$null | ConvertFrom-Json
if (-not $azAccount) {
    throw "Azure CLI is not authenticated. Run 'az login' and try again."
}
```

---

## Session Initialisation (First Use Only)

On the **first use of this skill in a session**, identify the Application Insights resource before
running any query. Store the resource ID in memory for the remainder of the session — do not ask again.

### Identify the Application Insights resource

1. Call `azure-mcp-group_list` to list all resource groups in the subscription.
2. For any groups that look App Insights–related (e.g. names containing `AppInsights`, `Insights`,
   `Monitoring`, or `D365`), call `azure-mcp-group_resource_list` to find resources of type
   `microsoft.insights/components`.
3. Present the options to the user and ask which one to target. Capture:
   - `$appInsightsName` — resource display name (e.g. `Application_Insights_Prod`)
   - `$appInsightsResourceId` — full ARM resource ID:
     `/subscriptions/{sub}/resourceGroups/{rg}/providers/microsoft.insights/components/{name}`

### Running queries

Always use `monitor_resource_log_query` with `$appInsightsResourceId` — **not**
`monitor_workspace_log_query` with a Log Analytics workspace name. The App Insights resource and
its backing Log Analytics workspace are different resources; querying the workspace directly will
miss App Insights–specific tables and context.

> **CRITICAL — `table` parameter is required.** Always supply the `table` parameter explicitly
> when calling `monitor_resource_log_query`. Omitting it will cause the call to fail with a
> "Missing Required options: --table" error. Set it to the primary table the KQL targets
> (e.g. `customEvents`, `exceptions`, or `pageViews`). When a query uses `union`, set `table`
> to the first table named in the union.

```
command     : monitor_resource_log_query
resource-id : <$appInsightsResourceId>
table       : customEvents   (or exceptions, pageViews as needed — REQUIRED, never omit)
query       : <KQL>
hours       : <lookback window>
limit       : 200
```

---

## Investigation Workflow

When investigating, follow this discipline:

1. **Explain before querying** — before running each query, briefly tell the user what you're about to
   run and why. E.g. *"First I'll check for exceptions linked to this user during that window — if
   there are none it confirms the form was hanging rather than failing."*
2. **Interpret before proceeding** — after each result, summarize what the data shows and what it
   rules in or out before running the next query.
3. **State your hypothesis** — if results support or contradict a theory, say so explicitly.
4. **Suggest next steps** — at each decision point, explain what the next query would investigate and
   why, then ask the user if they want to proceed or change direction.

This keeps the user informed and in control of the investigation, rather than running several queries
silently in sequence.

---

## Table Reference

See the individual reference files for full schema, customDimensions, and example KQL:

| Table | Reference File | Primary Use |
|---|---|---|
| `exceptions` | `reference/exceptions.md` | Batch and interactive errors from D365 AOS |
| `customEvents` | `reference/customEvents.md` | Batch task lifecycle events (Start / Finished / Failure) |
| `pageViews` | `reference/pageViews.md` | Interactive form load times and user activity |

---

## Key Correlation Fields

These fields appear across multiple tables and are the primary way to join or correlate records:

| Field | Where | Description |
|---|---|---|
| `activityId` | `customDimensions` on all D365 tables | Links a batch task's Start, Finished, and Failure events; also present on pageViews |
| `operation_Id` | Native on all tables | Standard App Insights correlation ID — links requests, dependencies, and traces for a single operation |
| `operation_ParentId` | Native on all tables | Parent operation for hierarchical tracing |
| `BatchJobId` | `customDimensions` | Links exceptions and customEvents back to the same batch job |
| `BatchTaskId` | `customDimensions` | Identifies the specific task within a job |
| `session_Id` | Native | Identifies a user's D365 session (numeric, e.g. `42259`) |
| `user_Id` | Native | D365 username (e.g. `jdoe`) for interactive events; `-AOS-` for system/batch |

---

## Common Investigation Patterns

### Retries vs new scheduled runs — always check TaskId

When a job shows multiple `BatchTaskStart` events with different `activityId` values after a
stuck or failed run, **do not assume these are new scheduled runs**. They may be retries of the
same task.

**How to tell them apart:**

| Signal | Retries of same task | New scheduled runs |
|---|---|---|
| `TaskId` (`BatchJobTaskId` / `BatchTaskId`) | **Same** across all starts | Different per run |
| `RetryCount` in `InfoMessage` | Increments: 0, 1, 2, … | Resets to 0 each run |
| D365 Batch Job History | One record in "Executing" state | New record per run |

When `RetryCount == RetriesOnFailure` on the latest start, the task has **exhausted all retries**
and will not restart automatically.

```kql
// Check whether "subsequent starts" are retries or new runs
let jobId = "5637370333";
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name == 'BatchTaskStart'
| where customDimensions has jobId
| extend cd               = parse_json(customDimensions)
| extend TaskId           = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))
| extend ActivityId       = tostring(cd['activityId'])
| extend RetryCount       = tostring(parse_json(tostring(cd['InfoMessage']))['RetryCount'])
| extend RetriesOnFailure = tostring(parse_json(tostring(cd['InfoMessage']))['RetriesOnFailure'])
| project timestamp, TaskId, ActivityId, RetryCount, RetriesOnFailure, cloud_RoleInstance
| order by timestamp asc
```

### Simultaneous multi-job failures = shared dependency

If multiple `BatchTaskFailure` events fire within seconds for the **same class**, the root cause
is almost always a **shared external dependency** — not per-job data. Check for:

- An external service being unavailable (e.g. `<ExternalService> error: Service Unavailable`)
- A shared configuration value that is misconfigured
- A network outage or scheduled maintenance window

The presence of 8 store/bank-specific jobs all failing at the exact same second rules out
per-job data as the cause and points immediately to something they all share. Look for
the common resource in the `outerMessage` on the `exceptions` table entries.

```kql
// Find classes with multiple simultaneous failures — shared dependency signal
customEvents
| where name == 'BatchTaskFailure'
| extend cd        = parse_json(customDimensions)
| extend ClassName = tostring(cd['ClassName'])
| extend BatchJobCaption = tostring(cd['BatchJobCaption'])
| summarize FailureCount = count(), Jobs = make_set(BatchJobCaption) by ClassName, TimeSlice = bin(timestamp, 1m)
| where FailureCount > 2
| order by TimeSlice desc
```

### Empty `RetryCount` / `RetriesOnFailure` = no self-recovery

When `RetriesOnFailure` is empty or zero on a `BatchTaskStart` event (RetryCount == 0), the job
has **no retry configuration** — it will stay failed until the next scheduled run, even if the
root cause (e.g. an external service outage) clears within minutes. This is worth flagging as an
operational gap: adding retries would allow jobs to self-recover from transient failures.

> **Important:** `RetryCount` and `RetriesOnFailure` are only populated on `BatchTaskStart` events,
> never on `BatchTaskFailure`. Do not query `BatchTaskFailure` for these fields — they will always
> be empty there regardless of whether retries are configured.

```kql
// Find jobs with no retry config — candidates for adding retries
// Check BatchTaskStart (RetryCount == 0 = initial scheduled run) for RetriesOnFailure
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name == 'BatchTaskStart'
| extend cd               = parse_json(customDimensions)
| extend ClassName        = tostring(cd['ClassName'])
| extend info             = parse_json(tostring(cd['InfoMessage']))
| extend RetryCount       = toint(info['RetryCount'])
| extend RetriesOnFailure = tostring(info['RetriesOnFailure'])
| where RetryCount == 0
| where isempty(RetriesOnFailure) or RetriesOnFailure == '0'
| summarize ScheduledStarts = count() by ClassName
| order by ScheduledStarts desc
```

### Get root cause call stack for a batch failure (start here)
```kql
// BatchTaskFailure has ExceptionType, ExceptionMessage, CallStack in customDimensions
// For custom classes, CallStack includes X++ source file names and line numbers
customEvents
| where name == 'BatchTaskFailure'
| extend cd          = parse_json(customDimensions)
| extend ClassName   = tostring(cd['ClassName'])
| extend ActivityId  = tostring(cd['activityId'])
| extend ExcType     = tostring(cd['ExceptionType'])
| extend CallStack   = tostring(cd['CallStack'])
| where isnotempty(CallStack)
| project timestamp, ClassName, ActivityId, ExcType, CallStack
| order by timestamp desc
```

### Trace all events for a batch job
```kql
let jobId = "5637280332";
union exceptions, customEvents
| where customDimensions has jobId
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Batch'
| order by timestamp asc
```

### Find the most frequent batch errors (deduplicated)
```kql
exceptions
| where timestamp > ago(24h)
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Batch'
| where outerMessage !in ('Update has been canceled because of an error.', 'Posting has been canceled.')
| extend CleanMessage = replace_string(outerMessage, 'Batch task failed: ', '')
| extend ActivityId = tostring(parse_json(customDimensions)['activityId'])
| summarize Count = count(), LastSeen = max(timestamp) by CleanMessage, ActivityId
| order by LastSeen desc
```

### Trace a batch error end-to-end: exceptions → customEvents
```kql
// Step 1: find a meaningful error and its activityId
exceptions
| where timestamp > ago(24h)
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Batch'
| where outerMessage !in ('Update has been canceled because of an error.', 'Posting has been canceled.')
| extend CleanMessage = replace_string(outerMessage, 'Batch task failed: ', '')
| extend ActivityId = tostring(parse_json(customDimensions)['activityId'])
| summarize Count = count(), LastSeen = max(timestamp) by CleanMessage, ActivityId
| order by LastSeen desc
| take 10

// Step 2: use the activityId from above to pull the full lifecycle
let aid = "<activityId from Step 1>";
union customEvents, exceptions
| where customDimensions has aid
| extend EventType = iif(itemType == 'customEvent', name, strcat('EXCEPTION: ', replace_string(outerMessage, 'Batch task failed: ', '')))
| extend cd = parse_json(customDimensions)
| extend ClassName = tostring(cd['ClassName'])
| extend JobName = tostring(cd['BatchJobCaption'])
| extend RetryCount = tostring(parse_json(tostring(cd['InfoMessage']))['RetryCount'])
| project timestamp, EventType, ClassName, JobName, RetryCount, cloud_RoleInstance
| order by timestamp asc
```

### Correlate a batch task from start to finish
```kql
let aid = "2c00a83c-ce54-0002-b894-352c54cedc01";
union customEvents, exceptions
| where customDimensions has aid
| order by timestamp asc
```

### Find all errors for a specific user session
```kql
let userId = "<username>";
exceptions
| where user_Id == userId
| order by timestamp desc
```

### Find slow form loads (over 5 seconds)
```kql
pageViews
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Interactive'
| where duration > 5000
| project timestamp, name, duration, user_Id, cloud_RoleInstance
| order by duration desc
```

### Check available batch threads and throttling
```kql
// Available threads per AOS node
customEvents
| where name == 'BatchThreadInfo'
| extend cd       = parse_json(customDimensions)
| extend info     = parse_json(tostring(cd['InfoMessage']))
| extend MaxThreads   = todecimal(info['MaxThreadCount'])
| extend CurrentTasks = todecimal(info['CurrentBatchTasks'])
| extend Reserved     = todecimal(info['ReservedNumberOfThreads'])
| extend Available    = MaxThreads - CurrentTasks - Reserved
| project timestamp, cloud_RoleInstance, Available, MaxThreads, CurrentTasks

// Throttling events (check CPU/memory/SQL DTU at time of throttle)
customEvents
| where name == 'BatchThrottled'
| extend info = parse_json(tostring(parse_json(customDimensions)['InfoMessage']))
| extend CPU  = round(toreal(info['CurrentMachineCpu']), 0)
| extend Mem  = info['CurrentMachineMemory']
| extend Dtu  = info['CurrentSqlDtu']
| project timestamp, cloud_RoleInstance, CPU, Mem, Dtu
| order by timestamp desc
```

### Check batch queue depths by priority
```kql
customEvents
| where name in ('BatchQueuesDetails', 'BatchPBSQueuesAndBuffersSizes')
| extend info     = parse_json(tostring(parse_json(customDimensions)['InfoMessage']))
| extend Normal   = toint(info['BatchNormalSchedulingQueue'])
| extend High     = toint(info['BatchHighSchedulingQueue'])
| extend Critical = toint(info['BatchCriticalSchedulingQueue'])
| extend Low      = toint(info['BatchLowSchedulingQueue'])
| extend Reserved = toint(info['BatchReservedCapacitySchedulingQueue'])
| project timestamp, Normal, High, Critical, Low, Reserved
| order by timestamp desc
```

### Check outbound dependency failures
```kql
dependencies
| where success == false
| project timestamp, target, name, resultCode, duration, cloud_RoleName
| order by timestamp desc
```

### Correlate an Azure Function failure end-to-end
```kql
let opId = "28d2e093a3d01ec8ebfaa226aa34cf46";
union requests, traces, dependencies
| where operation_Id == opId or operation_ParentId == opId
| order by timestamp asc
```

---

## KQL Gotchas

- **`order by` must precede `project`** when the sort column is renamed in `project`. If you rename `duration`
  to `DurationSec` inside `project` and then try to `order by duration`, KQL throws `SEM0100`. Always sort
  first, then project.
  ```kql
  // ✅ Correct
  | order by duration desc
  | take 50
  | project DurationSec = round(duration / 1000, 1), ...

  // ❌ Wrong — SEM0100 error
  | project DurationSec = round(duration / 1000, 1), ...
  | order by duration desc
  ```
- **Bogus duration values** — `pageViews` (and potentially `requests`) can contain corrupt duration records
  in the billions of seconds. Add `| where duration < 86400000` when sorting or aggregating by duration.
- **Time-bin bucketing can split retry sequences across buckets** — a retry sequence for a single scheduled
  run can span a bin boundary (e.g. a run that starts at 10:58 PM may not finish until 11:04 PM). When
  bucketing by `bin(timestamp, 1h)` or similar, a `BatchTaskFinished` for a given run may land in a
  different bucket than its originating `BatchTaskStart`. This is usually fine for volume/trend analysis,
  but can produce misleading per-run success/failure counts. For accurate per-run outcome analysis,
  group by `activityId` first (see the true success pattern in Notes), then aggregate by day.

## Notes

- `customDimensions` is returned as a **JSON string** — use `parse_json()` or `tostring(customDimensions['key'])` to extract fields.
- Batch telemetry uses `ExecutionMode == 'Batch'`; interactive user telemetry uses `ExecutionMode == 'Interactive'`.
- **`BatchJobCaption` is only reliably populated on `BatchTaskStart`** — it may be absent on `BatchTaskFailure` depending on how the error propagates.
- **`BatchTaskFailure` is the primary root cause source** — it has `ExceptionType`, `ExceptionMessage`, and `CallStack` in `customDimensions`. For custom X++ classes, `CallStack` includes source file names and line numbers. If `CallStack` is shallow (only `run():line N`), query the `exceptions` table by `activityId` and look for `ClassName == 'Global'` rows — those contain the real infolog error. Only fall back to D365 Batch Job History if the `exceptions` table only shows cascade messages.
- **`BatchTaskFinished` fires even when all retries are exhausted** — it is a task execution boundary event, not a success indicator. When a task exhausts its retries, D365 emits both `BatchTaskFailure` and `BatchTaskFinished` on the same `activityId` within milliseconds of each other (sub-second gap). A task that failed an earlier retry but ultimately succeeded will have its failure many seconds before `BatchTaskFinished` (the retry delay is at least several seconds). Counting `BatchTaskFinished` events alone will overcount successes. To distinguish a true success from an exhausted-retry termination, check whether the latest `BatchTaskFailure` is within 1 second of `BatchTaskFinished`:
  ```kql
  // True success = BatchTaskFinished with no co-occurring BatchTaskFailure (same activityId, within 1s)
  // Exhausted retries emit BatchTaskFailure and BatchTaskFinished within milliseconds on the same activityId.
  // A task that failed an earlier retry but succeeded later will have its latest failure many seconds
  // before BatchTaskFinished (retry delay). 1s tolerance safely separates the two cases.
  customEvents
  | where cloud_RoleName == 'ServiceFabric'
  | where name in ('BatchTaskFinished', 'BatchTaskFailure')
  | extend ActivityId = tostring(parse_json(customDimensions)['activityId'])
  | summarize HasFinished     = countif(name == 'BatchTaskFinished'),
              FinishedAt      = maxif(timestamp, name == 'BatchTaskFinished'),
              HasAnyFailure   = countif(name == 'BatchTaskFailure'),
              LatestFailureAt = maxif(timestamp, name == 'BatchTaskFailure')
    by ActivityId
  | where HasFinished > 0
  | extend Outcome = iff(HasAnyFailure > 0 and abs(datetime_diff('millisecond', LatestFailureAt, FinishedAt)) <= 1000, 'FullyErrored', 'Success')
  | summarize Count = count() by Outcome
  ```
- **`RetryCount` and `RetriesOnFailure` are only present on `BatchTaskStart`**, never on `BatchTaskFailure`. These fields are always empty on failure events regardless of retry configuration — do not use failure events to detect exhausted retries or missing retry config.
- The `InfoMessage` field in `customEvents` contains a nested JSON object; contents vary by event type. For lifecycle events: `Idempotent`, `RetriesOnFailure`, `RetryCount`, `IsErrorCaught`. For `BatchThreadInfo`: thread pool metrics. For `BatchThrottled`: resource utilization. For `BatchQueuesDetails`: priority queue depths.
- **`BatchJobTaskId` vs `BatchTaskId`** — the task record ID field name is inconsistent across event types. Use `iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))` to handle both.
- `requests`, `traces`, and `dependencies` data comes from **Azure Functions** integrations, not D365 AOS.
