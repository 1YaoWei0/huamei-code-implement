# Batch Thread Availability

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Thread Availability` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `500` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name == 'BatchThreadInfo'
| extend cd       = parse_json(customDimensions)
| extend info     = parse_json(tostring(cd['InfoMessage']))
| extend MaxThreads    = toint(info['MaxThreadCount'])
| extend CurrentTasks  = toint(info['CurrentBatchTasks'])
| extend Reserved      = toint(info['ReservedNumberOfThreads'])
| extend TaskQueueCount = toint(info['TaskQueueCount'])
| extend Available     = MaxThreads - CurrentTasks - Reserved
| extend BatchAOS      = tostring(split(cloud_RoleInstance, '-')[0])
| project timestamp, BatchAOS, Available, MaxThreads, CurrentTasks, Reserved, TaskQueueCount
| order by timestamp desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `timestamp` | When this thread snapshot was captured |
| `BatchAOS` | AOS batch node (e.g. `BATCHAOS3`) |
| `Available` | Threads free to pick up new tasks (`MaxThreads - CurrentTasks - Reserved`) |
| `MaxThreads` | Maximum configured batch threads for this node |
| `CurrentTasks` | Number of tasks currently executing on this node |
| `Reserved` | Threads held in reserve (not available for general scheduling) |
| `TaskQueueCount` | Number of tasks waiting in the local queue for this node |

---

## Notes

- `BatchThreadInfo` events are emitted periodically (approximately every minute) per AOS node.
- **`Available == 0`** means the node cannot accept new tasks until one of the running tasks finishes.
  If this persists across multiple snapshots, batch throughput is constrained by thread capacity.
- **`TaskQueueCount > 0`** combined with **`Available == 0`** confirms tasks are queuing behind a
  full thread pool — consider increasing max threads in Batch Server configuration.
- For a time-series view of thread pressure per AOS node, remove `| order by timestamp desc`
  and render `Available` as a line chart grouped by `BatchAOS`.
- To see the system-wide thread picture, summarize by `bin(timestamp, 5m)` and aggregate
  `min(Available)` — this highlights the worst-case availability window across all nodes.

---

## Report Table Header

```
| Timestamp | AOS | Available | Max Threads | Running | Reserved | Queued |
|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.timestamp) | $($r.BatchAOS) | $($r.Available) | $($r.MaxThreads) | $($r.CurrentTasks) | $($r.Reserved) | $($r.TaskQueueCount) |`n"
}
```
