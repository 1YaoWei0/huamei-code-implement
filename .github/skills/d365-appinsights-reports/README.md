# D365 App Insights Reports

A Copilot CLI skill for querying a Dynamics 365 Application Insights resource and generating
timestamped Markdown reports.

## What It Does

- Discovers available Application Insights resources and asks which one to target
- Runs pre-built KQL queries against the selected resource
- Generates a report with two sections: the KQL that was run, and the results as a table
- Outputs a well-formatted `.md` file into a per-run subdirectory — open in any Markdown viewer, import into Notion, or convert with your preferred tool

## Prerequisites

- Azure CLI authenticated (`az login`) with access to the target subscription

## Available Queries

| Query | Reference File | Description |
|---|---|---|
| Aggregated Batch Job Errors | `reference/aggregated-batch-job-errors.md` | Batch exceptions grouped by job, name, class, and error with counts |
| Batch Job Errors | `reference/batch-job-errors.md` | Raw batch exceptions per row ordered by timestamp |
| Finished Batch Jobs | `reference/finished-batch-jobs.md` | Completed batch task durations (top 30 by runtime) |
| Batch Jobs Not Ended | `reference/batch-jobs-not-ended.md` | Batch tasks that started but have not finished or errored |
| Form Telemetry | `reference/form-telemetry.md` | Interactive page view durations aggregated by form and company |

## Output Structure

Each report is saved directly into the user-chosen output directory as a single named `.md` file:

```
<OutputDir>/
├── BatchJobsNotEnded_20260417_124348.md
└── BatchExecutionHistory_20260522_162452.md
```

## Adding New Queries

1. Create a new file in `reference/` following the existing format (metadata, KQL, result columns, table header, row-building snippet)
2. Add a row for it in the **Available Queries** table in both this README and `SKILL.md`
