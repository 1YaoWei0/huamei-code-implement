# Batch Jobs Not Ended

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Jobs Not Ended` |
| Table | `customEvents` |
| Default Hours | `3` |
| Default Limit | `200` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name in ('BatchTaskStart', 'BatchTaskFinished', 'BatchTaskFailure')
| extend activityId = tostring(customDimensions['activityId'])
| extend EventType  = name
| extend JobId      = tostring(customDimensions['BatchJobId'])
| extend JobName    = tostring(coalesce(customDimensions['BatchJobCaption'], ''))
| extend TaskId     = tostring(coalesce(customDimensions['BatchJobTaskId'], customDimensions['BatchTaskId']))
| extend ClassId    = tostring(customDimensions['ClassName'])
| extend GroupId    = tostring(customDimensions['GroupId'])
| extend StartTime  = iff(name == 'BatchTaskStart',    timestamp, datetime(null))
| extend Ended      = iff(name == 'BatchTaskFinished', 1, 0)
| extend Errors     = iff(name == 'BatchTaskFailure',  1, 0)
| project activityId, EventType, JobId, JobName, ClassId, TaskId, GroupId, StartTime, Ended, Errors
| summarize
    Start   = min(StartTime),
    Ended   = sum(Ended),
    JobId   = any(JobId),
    JobName = max(JobName),
    TaskId  = max(TaskId),
    ClassId = max(ClassId),
    GroupId = max(GroupId),
    Errors  = sum(Errors)
    by activityId
| project activityId, Start, JobId, JobName, TaskId, ClassId, GroupId, RunTime = datetime_diff('minute', now(), Start), Errors, Ended
| where Ended == 0 and Errors == 0
| project activityId, Start, JobId, JobName, TaskId, ClassId, GroupId, RunTime
| order by RunTime desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `activityId` | Unique batch task activity identifier |
| `Start` | Task start timestamp |
| `JobId` | Batch job ID |
| `JobName` | Batch job caption |
| `TaskId` | Batch task ID |
| `ClassId` | Batch class name |
| `GroupId` | Batch group |
| `RunTime` | Minutes since task started |

---

## Report Table Header

```
| Activity ID | Job ID | Job Name | Class | Task ID | Group | Start | Run Time (min) |
|---|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.activityId) | $($r.JobId) | $($r.JobName) | $($r.ClassId) | $($r.TaskId) | $($r.GroupId) | $($r.Start) | $($r.RunTime) |`n"
}
```
