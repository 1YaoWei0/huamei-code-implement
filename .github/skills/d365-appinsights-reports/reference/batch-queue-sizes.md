# Batch Queue Sizes

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Queue Sizes` |
| Table | `customEvents` |
| Default Hours | `24` |
| Default Limit | `200` |

---

## KQL

```kql
customEvents
| where cloud_RoleName == 'ServiceFabric'
| where name in ('BatchQueuesDetails', 'BatchPBSQueuesAndBuffersSizes')
| extend cd   = parse_json(customDimensions)
| extend info = parse_json(tostring(cd['InfoMessage']))
| project
    timestamp,
    Low      = toint(info['BatchLowSchedulingQueue']),
    Normal   = toint(info['BatchNormalSchedulingQueue']),
    High     = toint(info['BatchHighSchedulingQueue']),
    Critical = toint(info['BatchCriticalSchedulingQueue']),
    Reserved = toint(info['BatchReservedCapacitySchedulingQueue']),
    ReadyBuffer           = toint(info['ReadyTasksBuffer']),
    ReadyBufferPriorities = toint(info['ReadyTasksBufferWithPriorities'])
| order by timestamp desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `timestamp` | Snapshot time |
| `Low` | Tasks waiting in the low-priority scheduling queue |
| `Normal` | Tasks waiting in the normal-priority scheduling queue |
| `High` | Tasks waiting in the high-priority scheduling queue |
| `Critical` | Tasks waiting in the critical-priority scheduling queue |
| `Reserved` | Tasks waiting in the reserved-capacity scheduling queue |
| `ReadyBuffer` | Tasks in the ready buffer (picked up, not yet started) |
| `ReadyBufferPriorities` | Ready buffer count including priority-weighted tasks |

---

## Notes

- A persistently growing `Normal` or `High` queue means tasks are being submitted faster than the
  batch server can process them — consider increasing max threads or adding AOS nodes.
- `Critical` and `Reserved` queues should normally be near zero; spikes here warrant investigation.
- `ReadyBuffer` represents tasks that have been picked up from the scheduling queue but haven't yet
  started executing — a large value here suggests AOS thread starvation.
- This report captures periodic snapshots; for a time-series view, remove `| order by timestamp desc`
  and chart `Normal` or `High` over time.
- **Event name variant** — Microsoft FastTrack dashboards use `BatchPBSQueuesAndBuffersSizes`
  (PBS = Priority-Based Scheduling); `BatchQueuesDetails` is the name used in earlier/current
  environments. The query handles both — whichever is present in your environment will return results.

---

## Report Table Header

```
| Timestamp | Low | Normal | High | Critical | Reserved | Ready Buffer |
|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $md += "| $($r.timestamp) | $($r.Low) | $($r.Normal) | $($r.High) | $($r.Critical) | $($r.Reserved) | $($r.ReadyBuffer) |`n"
}
```
