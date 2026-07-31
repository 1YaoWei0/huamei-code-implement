# Batch Priority and AOS Spread

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Priority and AOS Spread` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `200` |

---

## KQL — Priority Distribution

```kql
customEvents
| where name == 'BatchTaskStart'
| extend cd       = parse_json(customDimensions)
| extend Priority = iif(isnotempty(tostring(cd['Priority'])), tostring(cd['Priority']), 'Normal')
| extend TaskId   = iif(isnotempty(tostring(cd['BatchJobTaskId'])), tostring(cd['BatchJobTaskId']), tostring(cd['BatchTaskId']))
| distinct TaskId, Priority
| summarize TaskCount = count() by Priority
| order by TaskCount desc
```

## KQL — AOS Task Execution Spread

```kql
customEvents
| where name == 'BatchTaskStart'
| extend cd         = parse_json(customDimensions)
| extend BatchJobId = tostring(cd['BatchJobId'])
| extend BatchAOS   = tostring(split(cloud_RoleInstance, '-')[0])
| summarize TaskCount = count() by BatchAOS
| order by TaskCount desc
```

---

## Result Columns — Priority Distribution

| Column | Description |
|---|---|
| `Priority` | Task priority level (`Normal`, `High`, `Critical`, `Low`, etc.) |
| `TaskCount` | Number of distinct tasks that started at this priority |

## Result Columns — AOS Spread

| Column | Description |
|---|---|
| `BatchAOS` | AOS node name (e.g. `BATCHAOS3`) |
| `TaskCount` | Number of tasks that started on this node |

---

## Notes

- **Priority distribution** reveals if critical or high-priority tasks dominate the queue, which can
  starve normal-priority work. A healthy environment has most tasks at `Normal` priority.
- **AOS spread** shows load balancing across batch AOS nodes. If one node handles significantly more
  tasks than others, it may indicate uneven load distribution or batch group pinning.
- The `Priority` field defaults to `Normal` when absent — this is expected for older platform versions.
- Use `BatchJobId` filter in the spread query to check if a specific job is pinned to one AOS.

---

## Report Table Header — Priority Distribution

```
| Priority | Task Count |
|---|---|
```

## Report Table Header — AOS Spread

```
| Batch AOS | Task Count |
|---|---|
```

## Row-Building Snippet

```powershell
# Priority distribution
foreach ($r in $priorityResults) {
    $md += "| $($r.Priority) | $($r.TaskCount) |`n"
}

# AOS spread
foreach ($r in $aosResults) {
    $md += "| $($r.BatchAOS) | $($r.TaskCount) |`n"
}
```

## Skill Notes

This reference file contains **two queries**. When running this report:
1. Run the **Priority Distribution** query first and render its table under a `### Priority Distribution` heading.
2. Run the **AOS Spread** query second and render its table under a `### AOS Task Execution Spread` heading.
Both results belong in the same report file.
