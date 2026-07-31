# Batch Execution History

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Execution History` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `200` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name in ('BatchTaskStart', 'BatchTaskFinished', 'BatchTaskFailure')
| extend cd            = parse_json(customDimensions)
| extend ActivityId    = tostring(cd['activityId'])
| extend ClassName     = tostring(cd['ClassName'])
| extend BatchJobId    = tostring(cd['BatchJobId'])
| extend TaskId        = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))
| extend StartTime     = iff(name == 'BatchTaskStart',    timestamp, datetime(null))
| extend EndTime       = iff(name == 'BatchTaskFinished', timestamp, datetime(null))
| extend ErrorTime     = iff(name == 'BatchTaskFailure',  timestamp, datetime(null))
| extend RetryCount    = iff(name == 'BatchTaskStart', tostring(parse_json(tostring(cd['InfoMessage']))['RetryCount']), '')
| project StartTime, EndTime, ErrorTime, RetryCount, ActivityId, ClassName, BatchJobId, TaskId, RoleInstance = cloud_RoleInstance
| summarize
    StartTime      = min(StartTime),
    CompletionTime = max(EndTime),
    ErrorTime      = max(ErrorTime),
    RetryCount     = take_any(RetryCount),
    ClassName      = any(ClassName),
    BatchJobId     = any(BatchJobId),
    TaskId         = any(TaskId),
    BatchAOS       = any(tostring(split(RoleInstance, '-')[0]))
    by ActivityId
| where isnotempty(StartTime)
| extend ElapsedTime = iif(isnotempty(CompletionTime), CompletionTime, now()) - StartTime
| extend Failed = isnotempty(ErrorTime)
| order by StartTime desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `ActivityId` | Unique batch task activity identifier |
| `BatchAOS` | AOS node that ran the task (e.g. `BATCHAOS3`) |
| `BatchJobId` | Batch job record ID |
| `TaskId` | Individual task record ID |
| `ClassName` | X++ class that executed the task |
| `StartTime` | Task start timestamp |
| `CompletionTime` | Task finish timestamp (null if failed or still running) |
| `ErrorTime` | Failure timestamp (null if succeeded) |
| `ElapsedTime` | Duration (uses `now()` for tasks still running) |
| `Failed` | `true` if a `BatchTaskFailure` event was found |
| `RetryCount` | Number of prior retries before this attempt |

---

## Report Table Header

```
| Activity ID | AOS | Job ID | Class | Start | Completion | Elapsed | Failed | Retries |
|---|---|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $failed  = if ($r.Failed) { 'Yes' } else { 'No' }
    $md += "| $($r.ActivityId) | $($r.BatchAOS) | $($r.BatchJobId) | $($r.ClassName) | $($r.StartTime) | $($r.CompletionTime) | $($r.ElapsedTime) | $failed | $($r.RetryCount) |`n"
}
```
