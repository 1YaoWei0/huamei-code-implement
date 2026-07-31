---
name: d365-appinsights-reports
description: >
  Run KQL queries against a D365 Application Insights resource and generate a timestamped
  Markdown report. Use this skill whenever a user asks to run an App Insights query,
  generate a batch job error report, check D365 telemetry, or produce a report from query results.
---

# D365 App Insights Reports

## Overview

This skill queries a D365 Application Insights resource and produces a timestamped Markdown
report containing the KQL that was run and a results table. Reports are saved as `.md` files
into a per-run subdirectory under a user-chosen output directory.

---

## Prerequisites Check (First Use Only)

Before running any queries, verify that the Azure CLI is authenticated. Stop with a clear error
message if not:

```powershell
# 1 — Azure CLI authenticated
$azAccount = az account show 2>$null | ConvertFrom-Json
if (-not $azAccount) {
    throw "Azure CLI is not authenticated. Run 'az login' and try again."
}
```

---

## Session Initialisation (First Use Only)

On the **first use of this skill in a session**, you must collect two pieces of context before
running any query. Store these in memory for the remainder of the session — do not ask again.

### 1 — Identify the Application Insights resource

Use `azure-mcp-group_list` to list all resource groups, then call `azure-mcp-group_resource_list`
on groups with names suggesting monitoring (e.g. containing `AppInsights`, `Insights`,
`Monitoring`, or `D365`) to find resources of type `microsoft.insights/components`. Present the
options and ask the user which one to target. Capture:

- `$appInsightsName` — resource display name (e.g. `Application_Insights_Prod`)
- `$appInsightsResourceId` — full ARM resource ID:
  `/subscriptions/{sub}/resourceGroups/{rg}/providers/microsoft.insights/components/{name}`

### 2 — Confirm the report output directory

Ask the user where they would like reports saved. A sensible default suggestion is the Desktop.
Capture the path as `$baseOutputDir`. If the directory does not exist, create it with:

```powershell
New-Item -ItemType Directory -Path $baseOutputDir -Force
```

---

## Available Queries

Each query has its own reference file containing the full KQL body and column definitions.

| Reference File | Query Name | Description |
|---|---|---|
| `reference\aggregated-batch-job-errors.md` | Aggregated Batch Job Errors | Batch exceptions grouped by job, name, class, and error message with counts |
| `reference\batch-job-errors.md` | Batch Job Errors | Raw batch exceptions from the `exceptions` table, ordered by timestamp |
| `reference\batch-task-failures-callstack.md` | Batch Task Failures with Call Stack | `BatchTaskFailure` custom events with ExceptionType, ExceptionMessage, and CallStack — primary root cause report |
| `reference\batch-execution-history.md` | Batch Execution History | Start/Finished/Failure joined by activityId — shows elapsed time, failure flag, and retry count per task |
| `reference\finished-batch-jobs.md` | Finished Batch Jobs | Completed batch task durations from custom events |
| `reference\batch-jobs-not-ended.md` | Batch Jobs Not Ended | Batch tasks that started but have not finished or errored |
| `reference\batch-throttling-overview.md` | Batch Throttling Overview | Running vs throttled task counts in 10-minute bins over time |
| `reference\batch-thread-availability.md` | Batch Thread Availability | Per-AOS thread pool snapshots — available, running, reserved, and queued task counts |
| `reference\batch-server-configuration.md` | Batch Server Configuration | Max threads and reserved threads per AOS node — current configuration snapshot |
| `reference\batch-queue-sizes.md` | Batch Queue Sizes | Priority queue depths (Low/Normal/High/Critical/Reserved) and ready buffer snapshots |
| `reference\batch-priority-aos-spread.md` | Batch Priority and AOS Spread | Task count by priority level and by AOS node — load balancing and priority distribution |
| `reference\form-telemetry.md` | Form Telemetry | Interactive page view durations aggregated by form and company |

---

## Workflow

### Step 1 — Load the query reference

Load the relevant reference file from `reference\` to get the KQL body and result columns.

### Step 2 — Run the query

Use the `azure-mcp-monitor` tool with command `monitor_resource_log_query`:

> **CRITICAL — `table` parameter is required.** Always supply the `table` parameter explicitly.
> Omitting it will cause the call to fail with a "Missing Required options: --table" error.
> Set it to the primary table the KQL targets (as listed in the reference file). When a query
> uses `union`, set `table` to the first table named in the union.

```
resource-id : <$appInsightsResourceId from session context>
table       : <primary table from reference file — REQUIRED, never omit>
query       : <KQL body from reference file>
hours       : <as requested by user, default 3>
limit       : 200
```

### Step 3 — Generate the report

Each report is saved directly into `$baseOutputDir` as a single `.md` file, named by query
title and timestamp.

```powershell
$timestamp   = Get-Date -AsUTC -Format "yyyy-MM-dd HH:mm:ss"
$fileStamp   = Get-Date -AsUTC -Format "yyyyMMdd_HHmmss"
$safeTitle   = $queryTitle -replace '[^a-zA-Z0-9]', ''
$mdPath      = Join-Path $baseOutputDir "${safeTitle}_${fileStamp}.md"

# Build markdown
$md  = "# $queryTitle`n"
$safeResourceName = $appInsightsName -replace '_', '\_'
$md += "_Generated: $timestamp UTC | Time range: Last $hours hours | Source: $($safeResourceName)_`n`n"
$md += "---`n`n"
$md += "## Query`n`n"
$md += '```kql' + "`n"
$md += $query.Trim() + "`n`n"
$md += '```' + "`n`n"
$md += "---`n`n"
$md += "## Results`n`n"

# Build table header and rows from reference file snippets

$md | Out-File -FilePath $mdPath -Encoding utf8
```

### Step 4 — Confirm output

Report the file path to the user after generation, e.g.:

```
Report saved to: C:\Users\...\D365Reports\AggregatedBatchJobErrors_20260417_122859.md
```

---

## Notes

- Always show the user the final KQL before running if it has been modified from the reference.
- Default time range is **3 hours** unless the user specifies otherwise.
- The `limit` default is **200 rows**. Increase if the user expects more results.
