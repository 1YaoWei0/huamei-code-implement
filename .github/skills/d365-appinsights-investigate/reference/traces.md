# Table: traces

**Source:** Azure Functions (NOT D365 AOS)
**`cloud_RoleName`:** `<your-function-app>` and other Azure Function apps

> ⚠️ This table contains verbose diagnostic logs from Azure Functions, not D365 AOS.

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the trace was emitted |
| `message` | Log message text |
| `severityLevel` | `0` = Verbose, `1` = Information, `2` = Warning, `3` = Error, `4` = Critical |
| `operation_Id` | Correlation ID — links back to the parent `requests` record |
| `operation_ParentId` | Parent span ID |
| `cloud_RoleName` | Azure Function app name |
| `cloud_RoleInstance` | Function instance identifier |

## Azure Functions customDimensions

| Key | Description |
|---|---|
| `LogLevel` | `Information`, `Warning`, `Error` |
| `Category` | Log category (e.g. `Azure.Messaging.ServiceBus`, `Host.Results`) |
| `EventName` | SDK event name (e.g. `ReceiveMessageStart`, `ReceiveMessageCompleteCore`) |
| `EventId` | Numeric SDK event ID |
| `ProcessId` | OS process ID |
| `HostInstanceId` | Function host instance GUID |
| `prop__identifier` | Service Bus receiver identifier |
| `prop__messageCount` | Number of messages received in a batch |

## Example KQL

### Errors and warnings from Azure Functions
```kql
traces
| where severityLevel >= 2
| project timestamp, message, severityLevel, cloud_RoleName, operation_Id
| order by timestamp desc
```

### Trace logs for a specific function invocation
```kql
let opId = "<operation_Id>";
traces
| where operation_Id == opId or operation_ParentId == opId
| project timestamp, severityLevel, message
| order by timestamp asc
```

### Service Bus receive activity
```kql
traces
| extend EventName = tostring(parse_json(customDimensions)['EventName'])
| extend MsgCount  = toint(parse_json(customDimensions)['prop__messageCount'])
| where EventName in ('ReceiveMessageStart', 'ReceiveMessageCompleteCore')
| summarize TotalReceived = sum(MsgCount) by bin(timestamp, 5m), EventName
| order by timestamp desc
```
