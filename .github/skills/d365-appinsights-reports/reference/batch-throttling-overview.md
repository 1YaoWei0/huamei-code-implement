# Batch Throttling Overview

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Throttling Overview` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `200` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name in ('BatchThrottled', 'BatchTaskStart')
| summarize
    ThrottledTasks = countif(name == 'BatchThrottled'),
    RunningTasks   = countif(name == 'BatchTaskStart')
    by TimeSlice = bin(timestamp, 10m)
| project TimeSlice, RunningTasks, ThrottledTasks
| order by TimeSlice asc
```

---

## Result Columns

| Column | Description |
|---|---|
| `TimeSlice` | 10-minute time bucket |
| `RunningTasks` | Number of batch tasks that started in this window |
| `ThrottledTasks` | Number of throttle events fired in this window |

---

## Notes

- A throttle event (`BatchThrottled`) fires when D365 delays or defers a task due to resource
  pressure (CPU, memory, or SQL DTU).
- When `ThrottledTasks > 0`, query `batch-throttle-details.md` to see the CPU/Memory/SQL DTU
  readings at the time of throttling.
- High `ThrottledTasks` during peak `RunningTasks` periods indicates batch server capacity pressure.
- The `BatchThrottled` event's `InfoMessage` contains `CurrentMachineCpu`, `CurrentMachineMemory`,
  and `CurrentSqlDtu` — see the detailed throttle events report for breakdown.

---

## Report Table Header

```
| Time Slice | Running Tasks | Throttled Tasks |
|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.TimeSlice) | $($r.RunningTasks) | $($r.ThrottledTasks) |`n"
}
```
