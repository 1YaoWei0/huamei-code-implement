# Form Telemetry

## Query Metadata

| Property | Value |
|---|---|
| Title | `Form Telemetry` |
| Table | `pageViews` |
| Default Hours | `3` |
| Default Limit | `200` |

---

## KQL

```kql
pageViews
| where cloud_RoleName == 'ServiceFabric'
| extend Origin  = customDimensions['ExecutionMode']
| extend Company = customDimensions['LegalEntity']
| where Origin == 'Interactive'
| summarize
    NumberOfTimes      = count(),
    AverageDurationSec = round(avg(duration) / 1000),
    MinDurationSec     = min(duration) / 1000,
    MaxDurationSec     = max(duration) / 1000,
    TotalDurationSec   = sum(duration) / 1000
    by FormName = name, tostring(Company)
| order by AverageDurationSec desc
```

---

## Result Columns

| Column | Description |
|---|---|
| `FormName` | D365 form name |
| `Company` | Legal entity |
| `NumberOfTimes` | Total times the form was loaded |
| `AverageDurationSec` | Average load time in seconds |
| `MinDurationSec` | Minimum load time in seconds |
| `MaxDurationSec` | Maximum load time in seconds |
| `TotalDurationSec` | Total accumulated load time in seconds |

---

## Report Table Header

```
| Form Name | Company | Load Count | Avg Duration (s) | Min (s) | Max (s) | Total (s) |
|---|---|---|---|---|---|---|
```

## Row-Building Snippet

```powershell
foreach ($r in $results) {
    $form    = $r.FormName -replace '\|', '\|'
    $company = $r.Company  -replace '\|', '\|'
    $md += "| $form | $company | $($r.NumberOfTimes) | $($r.AverageDurationSec) | $($r.MinDurationSec) | $($r.MaxDurationSec) | $($r.TotalDurationSec) |`n"
}
```
