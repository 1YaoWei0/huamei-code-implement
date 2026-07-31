# Batch Server Configuration

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Server Configuration` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `50` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name == 'BatchThreadInfo'
| extend cd                     = parse_json(customDimensions)
| extend info                   = parse_json(tostring(cd['InfoMessage']))
| extend MaxThreadCount          = info['MaxThreadCount']
| extend ReservedNumberOfThreads = info['ReservedNumberOfThreads']
| summarize
    arg_max(timestamp, MaxThreadCount),
    arg_max(timestamp, ReservedNumberOfThreads)
    by cloud_RoleInstance
| project
    BatchAOS         = cloud_RoleInstance,
    MaxThreads       = MaxThreadCount,
    ReservedThreads  = ReservedNumberOfThreads
| order by BatchAOS asc
```

---

## Result Columns

| Column | Description |
|---|---|
| `BatchAOS` | AOS node name (e.g. `BATCHAOS1`) |
| `MaxThreads` | Maximum number of batch threads configured on this node |
| `ReservedThreads` | Number of threads reserved and unavailable for general tasks |

---

## Notes

- `MaxThreads - ReservedThreads` gives the number of threads theoretically available for batch tasks
  on each node. To see how many are in use at any moment, cross-reference with `BatchThreadInfo`'s
  `CurrentBatchTasks` field via the investigate skill's available-threads query.
- This report shows the **most recent** configuration snapshot for each AOS node — useful for
  verifying batch server sizing after a D365 environment scaling change.
- Reserved threads are typically held for priority or system tasks and should not be scheduled with
  normal work.

---

## Report Table Header

```
| Batch AOS | Max Threads | Reserved Threads |
|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.BatchAOS) | $($r.MaxThreads) | $($r.ReservedThreads) |`n"
}
```
