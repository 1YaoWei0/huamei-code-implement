# Batch Job Errors

## Query Metadata

| Property | Value |
|---|---|
| Title | `Batch Job Errors` |
| Table | `exceptions` |
| Default Hours | `3` |
| Default Limit | `200` |

---

## KQL

```kql
exceptions
| where cloud_RoleName == 'ServiceFabric'
| extend company     = customDimensions['LegalEntity']
| extend Origin      = customDimensions['ExecutionMode']
| where Origin == 'Batch'
| project
    timestamp,
    cloud_RoleName,
    company,
    Origin,
    BatchJobId   = customDimensions['BatchJobId'],
    BatchJobName = customDimensions['BatchJobCaption'],
    BatchClass   = customDimensions['ClassName'],
    outerMessage
| order by timestamp desc
```

---

## Result Columns

| Column | Source |
|---|---|
| `timestamp` | Native exception field |
| `cloud_RoleName` | Native exception field |
| `company` | `customDimensions['LegalEntity']` |
| `Origin` | `customDimensions['ExecutionMode']` |
| `BatchJobId` | `customDimensions['BatchJobId']` |
| `BatchJobName` | `customDimensions['BatchJobCaption']` |
| `BatchClass` | `customDimensions['ClassName']` |
| `outerMessage` | Native exception field |

---

## Report Table Header

```
| Timestamp | Role | Company | Batch Job ID | Batch Job Name | Batch Class | Error Message |
|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $ts      = $r.timestamp
    $role    = $r.cloud_RoleName -replace '\|', '\|'
    $company = $r.company        -replace '\|', '\|'
    $jobId   = $r.BatchJobId     -replace '\|', '\|'
    $jobName = $r.BatchJobName   -replace '\|', '\|'
    $class   = $r.BatchClass     -replace '\|', '\|'
    $msg     = $r.outerMessage   -replace '\|', '\|' -replace "`r`n|`r|`n", ' '
    $md += "| $ts | $role | $company | $jobId | $jobName | $class | $msg |`n"
}
```
