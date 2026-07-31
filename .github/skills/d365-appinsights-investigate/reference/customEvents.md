# Table: customEvents

**Source:** D365 AOS (`cloud_RoleName = 'ServiceFabric'`)
**Role Instances:** `BATCHAOS1`–`BATCHAOS10`

## Event Names

| Event Name | Description |
|---|---|
| `BatchTaskStart` | A batch task has begun execution |
| `BatchTaskFinished` | A batch task completed successfully |
| `BatchTaskFailure` | A batch task failed |

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the event was emitted |
| `name` | Event name (see above) |
| `user_Id` | D365 username; `-AOS-` for system-initiated tasks |
| `session_Id` | Numeric session ID |
| `cloud_RoleName` | `ServiceFabric` |
| `cloud_RoleInstance` | AOS batch node (e.g. `BATCHAOS5`) |

## D365 customDimensions

| Key | Present On | Description |
|---|---|---|
| `activityId` | All | Unique identifier linking Start/Finished/Failure for the same task |
| `ExecutionMode` | All | Always `Batch` for these events |
| `LegalEntity` | All | Company (e.g. `1001`, `dat`) |
| `BatchJobId` | All | Batch job record ID |
| `BatchJobCaption` | `BatchTaskStart` only | Human-readable job name (`<empty>` on Finished/Failure) |
| `BatchTaskId` | All | Individual task record ID |
| `ClassName` | All | X++ class executing the task |
| `GroupId` | All | Batch group (e.g. `TrickleB`, `ECOM`, `POS`, `OpenText`) |
| `Priority` | `BatchTaskStart` | `Normal`, `High`, etc. |
| `EventMessage` | All | Short description (e.g. `Executing one batch job`) |
| `Critical` | All | `True` / `False` |
| `elapsedMilliseconds` | `BatchTaskFinished` | Task duration in ms |
| `InfoMessage` | All | Nested JSON: `{"Idempotent":bool,"RetriesOnFailure":int,"RetryCount":int,"IsErrorCaught":bool}` |
| `eventId` | All | Internal event code (`Batch00001` = Start, `Batch00002` = Finished) |
| `UserGuid` | All | D365 user GUID |
| `environmentId` | All | D365 environment GUID |
| `aadTenantId` | All | Azure AD tenant GUID |

## Lifecycle Notes

- **`BatchTaskFailure` and `BatchTaskFinished` can fire at the same timestamp.** When `IsErrorCaught: true`
  on `BatchTaskFinished`, the class caught the error internally and completed cleanly from the framework's
  perspective. This is the normal pattern for posting classes like `LedgerPostBatchTaskBundle`.
- **`BatchJobCaption` is only reliably populated on `BatchTaskStart`.** It may or may not appear on
  `BatchTaskFailure` depending on how the error propagates — do not rely on it being present. Always
  correlate via `BatchJobId` back to a `BatchTaskStart` event with the same `activityId` to get the job name.
- **`ElapsedMs` is only populated on `BatchTaskFinished`**, not on `BatchTaskFailure`.
- **`RetryCount` vs `RetriesOnFailure`** — when `RetryCount == RetriesOnFailure`, the task has exhausted
  all retries. On `BatchTaskStart`, `IsErrorCaught: false` means the task hasn't yet encountered an error
  in the current attempt.
- **`BatchJobTaskId` field name inconsistency** — some events use `BatchTaskId`, others use `BatchJobTaskId`.
  When querying, handle both: `extend TaskId = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))`.
- **`BatchQueuesDetails` vs `BatchPBSQueuesAndBuffersSizes`** — these are two names for the same priority
  queue snapshot event. `BatchQueuesDetails` appears in some environments; Microsoft FastTrack dashboards
  reference `BatchPBSQueuesAndBuffersSizes`. Use `name in ('BatchQueuesDetails', 'BatchPBSQueuesAndBuffersSizes')`
  to cover both.

## Event Names

| Event Name | Description |
|---|---|
| `BatchTaskStart` | A batch task has begun execution |
| `BatchTaskFinished` | A batch task completed (success or caught error) |
| `BatchTaskFailure` | A batch task failed — includes call stack and exception details |
| `BatchThreadInfo` | Periodic snapshot of thread pool state per AOS node |
| `BatchThrottled` | A task was throttled — includes CPU, memory, SQL DTU metrics |
| `BatchQueuesDetails` | Snapshot of priority queue depths across scheduling queues (also emitted as `BatchPBSQueuesAndBuffersSizes` in some environments — see note below) |

## D365 customDimensions

| Key | Present On | Description |
|---|---|---|
| `activityId` | All | Unique identifier linking Start/Finished/Failure for the same task |
| `ExecutionMode` | All | Always `Batch` for these events |
| `LegalEntity` | All | Company (e.g. `1001`, `dat`) |
| `BatchJobId` | All | Batch job record ID |
| `BatchJobCaption` | `BatchTaskStart` (reliable) | Human-readable job name |
| `BatchTaskId` / `BatchJobTaskId` | All | Individual task record ID (field name inconsistent — see note above) |
| `ClassName` | All | X++ class executing the task |
| `GroupId` | All | Batch group (e.g. `TrickleB`, `ECOM`, `POS`, `OpenText`) |
| `Priority` | `BatchTaskStart` | `Normal`, `High`, etc. May be absent; default to `Normal` if missing |
| `EventMessage` | All | Short description |
| `Critical` | All | `True` / `False` |
| `elapsedMilliseconds` | `BatchTaskFinished` | Task duration in ms |
| `InfoMessage` | All | Nested JSON — contents vary by event type (see below) |
| `ExceptionType` | `BatchTaskFailure` | Exception type (e.g. `ErrorException`) |
| `ExceptionMessage` | `BatchTaskFailure` | Wrapper message — always generic; use `CallStack` for root cause |
| `CallStack` | `BatchTaskFailure` | **Full .NET call stack with X++ source file names and line numbers** — primary root cause field |
| `eventId` | All | Internal event code |
| `UserGuid` | All | D365 user GUID |
| `environmentId` | All | D365 environment GUID |
| `aadTenantId` | All | Azure AD tenant GUID |

### InfoMessage contents by event type

| Event | InfoMessage fields |
|---|---|
| `BatchTaskStart` / `BatchTaskFinished` | `Idempotent`, `RetriesOnFailure`, `RetryCount`, `IsErrorCaught` |
| `BatchThreadInfo` | `CurrentBatchTasks`, `TaskQueueCount`, `MaxThreadCount`, `ReservedNumberOfThreads` |
| `BatchThrottled` | `CurrentMachineCpu`, `CurrentMachineMemory`, `CurrentSqlDtu` |
| `BatchQueuesDetails` | `BatchLowSchedulingQueue`, `BatchNormalSchedulingQueue`, `BatchHighSchedulingQueue`, `BatchCriticalSchedulingQueue`, `BatchReservedCapacitySchedulingQueue`, `ReadyTasksBuffer`, `ReadyTasksBufferWithPriorities` |

## "Batch task failed:" Prefix Pattern

D365 logs **two exceptions** per batch task failure in the `exceptions` table:
1. The raw exception: `"Function X has been incorrectly called."`
2. A framework-wrapped version: `"Batch task failed: Function X has been incorrectly called."`

When aggregating or summarising errors, strip the prefix to deduplicate:
```kql
exceptions
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Batch'
| extend CleanMessage = replace_string(outerMessage, 'Batch task failed: ', '')
| summarize Count = count() by CleanMessage
| order by Count desc
```

## Example KQL

### Get root cause call stack for a batch failure
```kql
// BatchTaskFailure has the actual exception details — always check here first
customEvents
| where name == 'BatchTaskFailure'
| extend cd = parse_json(customDimensions)
| extend ClassName       = tostring(cd['ClassName'])
| extend JobId           = tostring(cd['BatchJobId'])
| extend ActivityId      = tostring(cd['activityId'])
| extend ExceptionType   = tostring(cd['ExceptionType'])
| extend CallStack       = tostring(cd['CallStack'])
| where isnotempty(CallStack)
| project timestamp, ClassName, JobId, ActivityId, ExceptionType, CallStack
| order by timestamp desc
```

### Batch execution history — join Start/Finished/Failure by activityId
```kql
customEvents
| where timestamp > ago(24h)
| where name in ('BatchTaskStart', 'BatchTaskFinished', 'BatchTaskFailure')
| extend cd            = parse_json(customDimensions)
| extend ActivityId    = tostring(cd['activityId'])
| extend ClassName     = tostring(cd['ClassName'])
| extend BatchJobId    = tostring(cd['BatchJobId'])
| extend TaskId        = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))
| extend StartTime     = iff(name == 'BatchTaskStart',    timestamp, datetime(null))
| extend EndTime       = iff(name == 'BatchTaskFinished', timestamp, datetime(null))
| extend ErrorTime     = iff(name == 'BatchTaskFailure',  timestamp, datetime(null))
| extend RetryCount    = iff(name == 'BatchTaskStart',    tostring(parse_json(tostring(cd['InfoMessage']))['RetryCount']), '')
| project StartTime, EndTime, ErrorTime, RetryCount, ActivityId, ClassName, BatchJobId, TaskId, RoleInstance = cloud_RoleInstance
| summarize
    StartTime      = min(StartTime),
    CompletionTime = max(EndTime),
    ErrorTime      = max(ErrorTime),
    RetryCount     = take_any(RetryCount),
    ClassName      = any(ClassName),
    BatchJobId     = any(BatchJobId),
    TaskId         = any(TaskId),
    RoleInstance   = any(RoleInstance)
    by ActivityId
| where isnotempty(StartTime)
| extend ElapsedTime = iif(isnotempty(CompletionTime), CompletionTime, now()) - StartTime
| extend Failed = isnotempty(ErrorTime)
| project ActivityId, ClassName, BatchJobId, TaskId, StartTime, CompletionTime, ElapsedTime, Failed, RetryCount, RoleInstance
| order by StartTime desc
```

### Available batch threads per AOS over time
```kql
customEvents
| where name == 'BatchThreadInfo'
| extend cd             = parse_json(customDimensions)
| extend info           = parse_json(tostring(cd['InfoMessage']))
| extend MaxThreads     = todecimal(info['MaxThreadCount'])
| extend CurrentTasks   = todecimal(info['CurrentBatchTasks'])
| extend Reserved       = todecimal(info['ReservedNumberOfThreads'])
| extend Available      = MaxThreads - CurrentTasks - Reserved
| extend BatchAOS       = tostring(split(cloud_RoleInstance, '-')[0])
| project timestamp, BatchAOS, Available, MaxThreads, CurrentTasks
```

### Throttling events with system metrics
```kql
customEvents
| where name == 'BatchThrottled'
| extend cd       = parse_json(customDimensions)
| extend info     = parse_json(tostring(cd['InfoMessage']))
| extend CPU      = round(toreal(info['CurrentMachineCpu']), 0)
| extend MemoryMB = info['CurrentMachineMemory']
| extend SqlDtu   = info['CurrentSqlDtu']
| project timestamp, cloud_RoleInstance, CPU, MemoryMB, SqlDtu
| order by timestamp desc
```

### Trace a batch task from Start to Finished/Failure by activityId
```kql
let aid = "2c00a83c-ce54-0002-f47d-402c54cedc01";
union customEvents, exceptions
| where customDimensions has aid
| extend EventType = iif(itemType == 'customEvent', name, strcat('EXCEPTION: ', replace_string(outerMessage, 'Batch task failed: ', '')))
| extend ClassName = tostring(parse_json(customDimensions)['ClassName'])
| extend JobName   = tostring(parse_json(customDimensions)['BatchJobCaption'])
| extend RetryCount = tostring(parse_json(tostring(parse_json(customDimensions)['InfoMessage']))['RetryCount'])
| project timestamp, EventType, ClassName, JobName, RetryCount, cloud_RoleInstance
| order by timestamp asc
```

### Average task duration by batch class
```kql
customEvents
| where name == 'BatchTaskFinished'
| extend ClassId  = tostring(parse_json(customDimensions)['ClassName'])
| extend Elapsed  = todouble(parse_json(customDimensions)['elapsedMilliseconds'])
| summarize AvgMs = avg(Elapsed), Count = count() by ClassId
| order by AvgMs desc
```
