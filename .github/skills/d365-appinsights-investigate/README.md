# D365 App Insights — Investigation Guide

A Copilot CLI skill for ad-hoc investigation and troubleshooting of Dynamics 365 telemetry
in Application Insights.

## What It Does

- Documents the schema and D365-specific `customDimensions` for all six telemetry tables
- Provides example KQL snippets for common investigation scenarios
- Explains how to correlate records across tables using `activityId`, `operation_Id`, `BatchJobId`, and `session_Id`

## Prerequisites

- Azure CLI authenticated (`az login`) with access to the target subscription

## When to Use This vs. d365-appinsights-reports

| Use `d365-appinsights-investigate` when... | Use `d365-appinsights-reports` when... |
|---|---|
| Exploring an issue ad-hoc | Running a known, repeatable query |
| You need to understand what data is available | You want a formatted PDF output |
| Tracing an error across multiple tables | Summarising batch job errors or form telemetry |
| Writing a new query from scratch | |

## Scope — D365 AOS Only

This skill covers **D365 AOS telemetry only**. This App Insights workspace also receives telemetry
from other applications (e.g. Azure Functions for third-party integrations). Those are out of scope
here — always filter by `cloud_RoleName == 'ServiceFabric'` to ensure you're looking at D365 data.

**D365 tables (in scope):**

| Table | Source | Reference File |
|---|---|---|
| `exceptions` | D365 AOS | `reference/exceptions.md` |
| `customEvents` | D365 AOS | `reference/customEvents.md` |
| `pageViews` | D365 AOS | `reference/pageViews.md` |

**Out of scope (Azure Functions / third-party integration):** `requests`, `traces`, `dependencies`

## Key Correlation Fields

| Field | Tables | Use |
|---|---|---|
| `activityId` (customDimensions) | `customEvents`, `exceptions`, `pageViews` | Links batch task Start/Finished/Failure |
| `operation_Id` | `requests`, `traces`, `dependencies` | Links Azure Function spans end-to-end |
| `BatchJobId` (customDimensions) | `exceptions`, `customEvents` | Groups all events for a single batch job |
| `user_Id` | All | D365 username for interactive; `-AOS-` for batch/system |
| `session_Id` | `exceptions`, `pageViews`, `customEvents` | D365 user session |
