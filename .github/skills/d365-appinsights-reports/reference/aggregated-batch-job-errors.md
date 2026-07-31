# Aggregated Batch Job Errors

## Query Metadata

| Property | Value |
|---|---|
| Title | `Aggregated Batch Job Errors` |
| Table | `exceptions` |
| Default Hours | `3` |
| Default Limit | `200` |

---

## KQL

```kql
exceptions
| where cloud_RoleName == 'ServiceFabric'
| extend Origin = customDimensions['ExecutionMode']
| where Origin == 'Batch'
| extend BatchJobId   = tostring(customDimensions['BatchJobId'])
| extend BatchJobName = tostring(customDimensions['BatchJobCaption'])
| extend BatchClass   = tostring(customDimensions['ClassName'])
| summarize ErrorCount = count() by BatchJobId, BatchJobName, BatchClass, outerMessage
| order by BatchJobId asc, ErrorCount desc
```

---

## Result Columns

| Column | Source |
|---|---|
| `BatchJobId` | `customDimensions['BatchJobId']` |
| `BatchJobName` | `customDimensions['BatchJobCaption']` |
| `BatchClass` | `customDimensions['ClassName']` |
| `outerMessage` | Native exception field |
| `ErrorCount` | Aggregated count |

---

## Report Table Header

```
| Batch Job ID | Batch Job Name | Batch Class | Error Message | Count |
|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $jobId   = $r.BatchJobId   -replace '\|', '\|'
    $jobName = $r.BatchJobName -replace '\|', '\|'
    $class   = $r.BatchClass   -replace '\|', '\|'
    $msg     = $r.outerMessage -replace '\|', '\|' -replace "`r`n|`r|`n", ' '
    $md += "| $jobId | $jobName | $class | $msg | $($r.ErrorCount) |`n"
}
```
