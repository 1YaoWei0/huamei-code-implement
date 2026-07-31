# SIF Entity — Setup Parameters

Resolve all tokens and derived names before writing any XML.

---

## Step 0 — Gather Entity Parameters

| Token | Description | Outbound example | Inbound example |
|-------|-------------|------------------|-----------------|
| `{Prefix}` | Model short prefix | `sun` | `sun` |
| `{IntCode}` | Integration code (matches core engine) | `3PL` | `3PL` |
| `{EnumValue}` | Integration type enum value | `sun3PL` | `sun3PL` |
| `{EntityName}` | PascalCase name for this data set | `ASN` | `ASNReceipt` |
| `{Direction}` | `Outbound` or `Inbound` | `Outbound` | `Inbound` |
| `{IntTicket}` | Ticket number for header comments | `INT-00001` | `INT-00002` |
| `{Author}` | Developer name | `Developer Name` | `Developer Name` |
| `{Date}` | Date | `MM/DD/YYYY` | `MM/DD/YYYY` |
| `{Model}` | Target model folder | `SunriseIntegrationFramework3PL` | `SunriseIntegrationFramework3PL` |

---

## Label and Field Tokens

These tokens must be resolved per entity. **Label keys must be newly created** in the model's label
file (`en-US.label.txt`) — confirm the label value with the developer before writing XML.

| Token | Description | Example |
|-------|-------------|---------|
| `{LabelKeyForMessageTable}` | Label key for the message table | `ASNMessageTable` |
| `{LabelKeyForStagingTable}` | Label key for the staging table | `ASNStagingTable` |
| `{LabelKeyForEntity}` | Label key for the data entity view | `ASNEntity` |
| `{PluralPublicName}` | Plural public collection name for the data entity (used in OData) | `ASNMessages` |
| `{SingularPublicName}` | Singular public entity name for the data entity (used in OData) | `ASNMessage` |
| `{PrimaryKeyField1}` | First natural key field shown in the table browser title | `MessageId` |
| `{PrimaryKeyField2}` | Second natural key field shown in the table browser title (optional) | `LineNum` |
| `{NaturalKeyField1}` ... `{NaturalKeyFieldN}` | One or more natural key fields that uniquely identify a record within a message. Include as many as needed in `processingKey()` and `<Keys>`. | `ItemId`, `LineNum` |

---

## Derived Names

Used throughout all steps:

| Derived Name | Pattern | Outbound example | Inbound example |
|---|---|---|---|
| Message table | `{Prefix}{IntCode}{EntityName}Message` | `sun3PLASNMessage` | `sun3PLASNReceiptMessage` |
| Staging table | `{Prefix}{IntCode}{EntityName}Staging` | `sun3PLASNStaging` | `sun3PLASNReceiptStaging` |
| Data entity view | `{Prefix}{IntCode}{EntityName}Entity` | `sun3PLASNEntity` | `sun3PLASNReceiptEntity` |
| Entity class (outbound) | `{Prefix}{IntCode}Entity_{EntityName}` | `sun3PLEntity_ASN` | — |
| Entity class (inbound) | `{Prefix}INT{IntCode}Entity_{EntityName}` | — | `sunINT3PLEntity_ASNReceipt` |

> **Naming convention note:** Outbound entity classes use `{Prefix}{IntCode}Entity_{Name}`;
> inbound classes often use `{Prefix}INT{IntCode}Entity_{Name}`. The `INT` segment (short for
> "Integration") is a visual separator between the model prefix and the integration code — it has
> no functional significance. Match the convention already established for the integration type
> you are extending.

---

## File Path Pattern

All files go in:

```
Metadata\{Model}\{Model}\Ax{ObjectType}\{ObjectName}.xml
```

| Object | ObjectType | ObjectName example |
|--------|------------|--------------------|
| Message table | `AxTable` | `sun3PLASNMessage` |
| Staging table | `AxTable` | `sun3PLASNStaging` |
| Data entity view | `AxDataEntityView` | `sun3PLASNEntity` |
| Entity class | `AxClass` | `sun3PLEntity_ASN` |
