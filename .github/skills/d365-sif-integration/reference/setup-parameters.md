# SIF Integration — Setup Parameters

## Step 0 — Gather Integration Parameters

Before writing any XML, resolve these values. You will substitute them throughout:

| Token | Description | 3PL Example |
|-------|-------------|------------|
| `{Prefix}` | Model short prefix (lowercase) | `sun` |
| `{IntCode}` | Short integration code (PascalCase) | `3PL` |
| `{EnumValue}` | Enum value name (camelCase with prefix) | `sun3PL` |
| `{EnumLabel}` | Label key for the integration type | `@sunThreePL:ThreePL` |
| `{IntTicket}` | Ticket/issue number for header comment | `INT-00001` |
| `{Author}` | Developer name for header comment | `Developer Name` |
| `{Date}` | Date for header comment | `MM/DD/YYYY` |
| `{Model}` | Target model folder name | `SunriseIntegrationFramework3PL` |
| `{SeqRefLabel}` | Label for number seq reference help | `@sunThreePL:OutboundMsgIdHelpText` |
| `{SeqRefTitle}` | Label for number seq reference title | `@sunThreePL:OutboundMsgId` |
| `{ProcessingCaption}` | Label for controller dialog caption | `@sunThreePL:IntMsgProcessing` |
| `{BatchTaskLevelLabel}` | Label for batch task level description | `@sunThreePL:MsgBatchTaskLevel` |
| `{EntityNameLabel}` | Label for entity name field in contract dialog | `@sunThreePL:IntegrationEntityName` |
| `{MsgProcessingFailedLabel}` | Label for batch task processing failure error (takes one `%1` arg: the processing key) | `@sunThreePL:MsgProcessingFailed` |

Derived names (apply consistently throughout all objects):

| Derived Name | Pattern | 3PL Example |
|---|---|---|
| EDT name | `{Prefix}{IntCode}OutboundMessageId` | `sun3PLOutboundMessageId` |
| SeqModule class | `{Prefix}Int{IntCode}SeqModule` | `sun3PLNumberSeqModuleSunInt` |
| Task table | `{Prefix}Int{IntCode}MessageProcessingTask` | `sun3PLMessageProcessingTask` |
| Base entity class | `{Prefix}{IntCode}Entity_Base` | `sun3PLEntity_Base` |
| Contract class | `{Prefix}Int{IntCode}MessageProcessingContract` | `sun3PLMessageProcessingContract` |
| UI builder class | `{Prefix}Int{IntCode}MessageProcessingUIBuilder` | `sun3PLMessageProcessingUIBuilder` |
| Processing class | `{Prefix}Int{IntCode}MessageProcessing` | `sun3PLMessageProcessing` |
| Batch task class | `{Prefix}Int{IntCode}MessageProcessingBatchTask` | `sun3PLMessageProcessingBatchTask` |
| Controller class | `{Prefix}Int{IntCode}MessageProcessingController` | `sun3PLMessageProcessingController` |
| Message form class | `{Prefix}Int{IntCode}MessageForm` | `sun3PLMessageForm` |
| EventHandler class | `{Prefix}Int{IntCode}Table_sunIntEntitySetup_EventHandler` | `sun3PLTable_sunIntEntitySetup_EventHandler` |
| Helper class | `{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper` | `sun3PLTable_sunIntEntitySetup_Helper` |
| Outbound queue processor extension *(optional)* | `{Prefix}Class_sunIntOutboundQueueProcessor_Extension` | `sun3PLClass_sunIntOutboundQueueProcessor_Extension` |

All files go in:
```
Metadata\{Model}\{Model}\Ax{ObjectType}\{ObjectName}.xml
```
