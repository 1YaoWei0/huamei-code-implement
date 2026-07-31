# Table: requests

**Source:** Azure Functions (NOT D365 AOS)
**`cloud_RoleName`:** `<your-function-app>` and other Azure Function apps

> ⚠️ This table does **not** contain D365 AOS request telemetry. It captures Azure Function
> invocations triggered by Service Bus messages and other bindings.

## Native Fields

| Field | Description |
|---|---|
| `timestamp` | When the function was invoked |
| `name` | Azure Function name (e.g. `ProductSyncTrigger`) |
| `success` | `True` / `False` |
| `resultCode` | HTTP result code or `0` for non-HTTP |
| `duration` | Execution time in milliseconds |
| `performanceBucket` | Bucketed duration |
| `operation_Name` | Function name (same as `name`) |
| `operation_Id` | Correlation ID — use to link traces and dependencies |
| `cloud_RoleName` | Azure Function app name (e.g. `<your-function-app>`) |
| `cloud_RoleInstance` | Function instance identifier |

## Azure Functions customDimensions

| Key | Description |
|---|---|
| `InvocationId` | Unique Azure Functions invocation GUID |
| `FunctionExecutionTimeMs` | Precise execution duration |
| `FullName` | Fully qualified function name (e.g. `Functions.ProductSyncTrigger`) |
| `HostInstanceId` | Function host instance GUID |
| `LogLevel` | `Information`, `Warning`, `Error` |
| `Category` | Log category (e.g. `Host.Results`) |
| `az.namespace` | Azure service namespace (e.g. `Microsoft.ServiceBus`) |
| `messaging.system` | `servicebus` |
| `messaging.destination.name` | Service Bus topic/subscription (e.g. `product_out/Subscriptions/D365`) |
| `messaging.operation` | `process` |
| `server.address` | Service Bus namespace hostname |

## Example KQL

### Failed function invocations
```kql
requests
| where success == false
| project timestamp, name, resultCode, DurationSec = round(duration / 1000, 1), cloud_RoleName
| order by timestamp desc
```

### Long-running function invocations (over 1 minute)
```kql
requests
| where duration > 60000
| project timestamp, name, DurationSec = round(duration / 1000, 1), operation_Id, cloud_RoleName
| order by duration desc
```

### Function invocation volume by function name
```kql
requests
| summarize Count = count(), FailCount = countif(success == false), AvgSec = round(avg(duration) / 1000, 1) by name
| order by Count desc
```

### Trace a specific invocation end-to-end
```kql
let opId = "<operation_Id from a request>";
union requests, traces, dependencies
| where operation_Id == opId or operation_ParentId == opId
| order by timestamp asc
```
