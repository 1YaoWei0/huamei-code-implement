# Finished Batch Jobs

## Query Metadata

| Property | Value |
|---|---|
| Title | `Finished Batch Jobs` |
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
| extend EndTime    = iff(name == 'BatchTaskFinished', timestamp, datetime(null))
| project activityId, EventType, JobId, JobName, ClassId, TaskId, GroupId, StartTime, EndTime
| summarize
    Start   = min(StartTime),
    End     = max(EndTime),
    JobId   = any(JobId),
    JobName = max(JobName),
    TaskId  = max(TaskId),
    ClassId = max(ClassId),
    GroupId = max(GroupId)
    by activityId
| project
    activityId,
    Start,
    End,
    JobId,
    JobName,
    TaskId,
    ClassId,
    GroupId,
    RunTime    = End - Start,
    RunTimeInt = datetime_diff('second', End, Start)
| where RunTimeInt > 0
| order by RunTime desc
| top 30 by RunTimeInt
```

---

## Result Columns

| Column | Description |
|---|---|
| `activityId` | Unique batch task activity identifier |
| `Start` | Task start timestamp |
| `End` | Task finish timestamp |
| `JobId` | Batch job ID |
| `JobName` | Batch job caption |
| `TaskId` | Batch task ID |
| `ClassId` | Batch class name |
| `GroupId` | Batch group |
| `RunTime` | Duration (timespan) |
| `RunTimeInt` | Duration as integer (seconds) |

---

## Report Table Header

```
| Activity ID | Job ID | Job Name | Class | Task ID | Group | Start | End | Run Time |
|---|---|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.activityId) | $($r.JobId) | $($r.JobName) | $($r.ClassId) | $($r.TaskId) | $($r.GroupId) | $($r.Start) | $($r.End) | $($r.RunTime) |`n"
}
```
