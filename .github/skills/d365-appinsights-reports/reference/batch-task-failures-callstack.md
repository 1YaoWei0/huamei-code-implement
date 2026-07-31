# Batch Task Failures with Call Stack

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Task Failures with Call Stack` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `200` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name == 'BatchTaskFailure'
| extend cd              = parse_json(customDimensions)
| extend ActivityId      = tostring(cd['activityId'])
| extend ClassName       = iif(tostring(cd['ClassName']) == '<empty>', '', tostring(cd['ClassName']))
| extend BatchJobId      = tostring(cd['BatchJobId'])
| extend BatchJobCaption = tostring(cd['BatchJobCaption'])
| extend TaskId          = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))
| extend EventMessage    = tostring(cd['EventMessage'])
| extend ExceptionType   = tostring(cd['ExceptionType'])
| extend ExceptionMessage = tostring(cd['ExceptionMessage'])
| extend CallStack       = tostring(cd['CallStack'])
| project
    timestamp,
    cloud_RoleInstance,
    ActivityId,
    BatchJobId,
    BatchJobCaption,
    ClassName,
    TaskId,
    EventMessage,
    ExceptionType,
    ExceptionMessage,
    CallStack
| order by timestamp desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `timestamp` | When the failure was recorded |
| `cloud_RoleInstance` | AOS node (e.g. `BATCHAOS5`) |
| `ActivityId` | Correlates to `BatchTaskStart` and `BatchTaskFinished` events |
| `BatchJobId` | Batch job record ID |
| `BatchJobCaption` | Batch job name (may be empty — correlate via `BatchJobId` if needed) |
| `ClassName` | X++ class that failed |
| `TaskId` | Individual task record ID |
| `EventMessage` | Short D365 framework description of the event (e.g. `Executing one batch job`) |
| `ExceptionType` | Exception type (e.g. `ErrorException`) |
| `ExceptionMessage` | Wrapper message — often generic; see `CallStack` for root cause |
| `CallStack` | Full call stack with X++ source file names and line numbers for custom classes |

---

## Notes

- `CallStack` is the primary diagnostic field. For custom X++ classes it includes the exact source
  file (e.g. `AxClass_pacFinDimUtility.xpp:line 104`) and call chain to the failure point.
- For framework-level classes (e.g. `LedgerPostBatchTaskBundle`), the call stack may only show
  `BatchTaskBundle.run()` — in those cases, check D365 Batch Job History for the infolog message.
- `ExceptionMessage` is sometimes a generic telemetry wrapper message; do not rely on it alone.
- To see the cascade exceptions triggered by the same failure, join on `ActivityId` against the
  `exceptions` table.

---

## Report Table Header

```
| Timestamp | AOS | Job ID | Job Name | Class | Event Message | Exception Type | Exception Message | Call Stack |
|---|---|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $ts      = $r.timestamp
    $aos     = $r.cloud_RoleInstance -replace '\|', '\|'
    $jobId   = $r.BatchJobId         -replace '\|', '\|'
    $jobName = $r.BatchJobCaption    -replace '\|', '\|'
    $class   = $r.ClassName          -replace '\|', '\|'
    $evtMsg  = $r.EventMessage       -replace '\|', '\|'
    $excType = $r.ExceptionType      -replace '\|', '\|'
    $excMsg  = $r.ExceptionMessage   -replace '\|', '\|' -replace "`r`n|`r|`n", ' '
    $stack   = $r.CallStack          -replace '\|', '\|' -replace "`r`n|`r|`n", ' '
    $md += "| $ts | $aos | $jobId | $jobName | $class | $evtMsg | $excType | $excMsg | $stack |`n"
}
```
