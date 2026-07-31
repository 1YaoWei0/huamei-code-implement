# Table: pageViews

**Source:** D365 AOS (`cloud_RoleName = 'ServiceFabric'`)
**Role Instances:** `AOS1`–`AOS10` (interactive users only — not BATCHAOS)

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the form was loaded |
| `name` | D365 form name (e.g. `InventTablePreview`, `pacIntOpenTextMessages`) |
| `duration` | Load time in milliseconds |
| `performanceBucket` | Bucketed duration: `<250ms`, `250ms-500ms`, `500ms-1sec`, `1sec-3sec`, `3sec-7sec`, `7sec-15sec`, `15sec-30sec`, `>30sec` |
| `url` | Always empty for D365 |
| `user_Id` | D365 login name (e.g. `jdoe`, `jsmith`) |
| `session_Id` | Numeric D365 session ID |
| `cloud_RoleName` | `ServiceFabric` |
| `cloud_RoleInstance` | AOS node (e.g. `AOS4`) |

## D365 customDimensions

| Key | Description |
|---|---|
| `ExecutionMode` | Always `Interactive` for page views |
| `LegalEntity` | Company (e.g. `1001`) |
| `BatchJobId` | Always `0` for interactive events |
| `activityId` | Unique GUID per form load |
| `environmentId` | D365 environment GUID |
| `aadTenantId` | Azure AD tenant GUID |

## Data Quality Notes

- **Bogus durations exist** — some records have duration values in the billions of seconds (corrupt telemetry).
  Always add `| where duration < 86400000` (24h cap in ms) when ordering or averaging by duration.
- **Column renaming and `order by`** — if you rename `duration` in a `project` statement, `order by` must
  come *before* the `project`, or KQL will fail with `SEM0100 'order' operator: Failed to resolve scalar expression`.

## Example KQL

### Slowest forms in the last 24 hours
```kql
pageViews
| extend Origin = tostring(parse_json(customDimensions)['ExecutionMode'])
| where Origin == 'Interactive'
| where duration > 5000 and duration < 86400000
| order by duration desc
| take 50
| project timestamp, FormName = name, DurationSec = round(duration / 1000, 1), performanceBucket, user_Id, cloud_RoleInstance
```

### Form load frequency and average duration by form
```kql
pageViews
| extend Company = tostring(parse_json(customDimensions)['LegalEntity'])
| where duration < 86400000
| summarize
    Loads  = count(),
    AvgSec = round(avg(duration) / 1000, 1),
    MaxSec = round(max(duration) / 1000, 1)
    by name, Company
| order by AvgSec desc
```

### Active users in the last hour
```kql
pageViews
| where timestamp > ago(1h)
| summarize FormLoads = count(), Forms = dcount(name) by user_Id
| order by FormLoads desc
```

### Load time trend for a specific form
```kql
pageViews
| where name == 'LedgerTransVoucherQuery'
| where duration < 86400000
| order by timestamp desc
| project timestamp, DurationSec = round(duration / 1000, 1), user_Id, performanceBucket
```

### Distinguish node problem vs user/data problem
When a user has slow loads, check whether other users on the same AOS node
were also slow during the same window. If others are fast, the issue is
user-specific (query criteria, data volume). If others are also slow, the
node itself may be degraded.

```kql
// Step 1 — find the affected user's node and time window
pageViews
| where user_Id == '<username>'
| where duration < 86400000
| order by duration desc
| take 5
| project timestamp, FormName = name, DurationSec = round(duration / 1000, 1), cloud_RoleInstance

// Step 2 — check other users on the same node in the same window
pageViews
| where timestamp between (datetime(2026-01-01T08:00:00Z) .. datetime(2026-01-01T10:00:00Z))
| where cloud_RoleInstance == 'AOS3'
| where user_Id != '<username>'
| where duration < 86400000
| order by duration desc
| take 20
| project timestamp, FormName = name, DurationSec = round(duration / 1000, 1), performanceBucket, user_Id
```
