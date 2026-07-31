# SIF Integration — Status Queries, Workspace Tiles, and Workspace Form

## Step 17 — Status Queries

Create **seven** queries in total: one base query that filters by integration type, plus six
status-filtered variants that each add a second range on `MessageStatus`.

All queries are `AxQueryComposite` type and extend the shared `sunIntEntityMessages` composite query.

### 17a — Base Query

**File:** `Metadata\{Model}\{Model}\AxQuery\{Prefix}Int{IntCode}Message.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxQuery xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns=""
    i:type="AxQueryComposite">
    <Name>{Prefix}Int{IntCode}Message</Name>
    <SourceCode>
        <Methods>
            <Method>
                <Name>classDeclaration</Name>
                <Source><![CDATA[
[Query]
public class {Prefix}Int{IntCode}Message extends QueryRun
{
}
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
    <Query>sunIntEntityMessages</Query>
    <Havings />
    <Ranges>
        <AxQueryCompositeRange>
            <Name>CompositeQueryRange1</Name>
            <DataSource>sunIntEntitySetup</DataSource>
            <Field>IntegrationType</Field>
            <Status>Locked</Status>
            <Value>{EnumValue}</Value>
        </AxQueryCompositeRange>
    </Ranges>
</AxQuery>
```

### 17b — Status-Filtered Queries

Each status query uses the same structure as the base query with one additional locked range on
`sunIntMessage.MessageStatus`. Create one file per row in the table below.

**File pattern:** `Metadata\{Model}\{Model}\AxQuery\{QueryName}.xml`

| Query name | `<Name>` | `MessageStatus` Value |
|---|---|---|
| `{Prefix}Int{IntCode}MessagesCancelled` | `{Prefix}Int{IntCode}MessagesCancelled` | `Cancelled` |
| `{Prefix}Int{IntCode}MessagesErrored` | `{Prefix}Int{IntCode}MessagesErrored` | `Error` |
| `{Prefix}Int{IntCode}MessagesPart` | `{Prefix}Int{IntCode}MessagesPart` | `PartiallyProcessed` |
| `{Prefix}Int{IntCode}MessagesPendingApproval` | `{Prefix}Int{IntCode}MessagesPendingApproval` | `PendingApproval` |
| `{Prefix}Int{IntCode}MessagesPendingProcessing` | `{Prefix}Int{IntCode}MessagesPendingProcessing` | `PendingProcessing` |
| `{Prefix}Int{IntCode}MessagesProcessed` | `{Prefix}Int{IntCode}MessagesProcessed` | `Processed` |

**Status query template** (replace `{QueryName}` and `{StatusValue}` per row above):

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxQuery xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns=""
    i:type="AxQueryComposite">
    <Name>{QueryName}</Name>
    <SourceCode>
        <Methods>
            <Method>
                <Name>classDeclaration</Name>
                <Source><![CDATA[
[Query]
public class {QueryName} extends QueryRun
{
}
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
    <Query>sunIntEntityMessages</Query>
    <Havings />
    <Ranges>
        <AxQueryCompositeRange>
            <Name>CompositeQueryRange1</Name>
            <DataSource>sunIntEntitySetup</DataSource>
            <Field>IntegrationType</Field>
            <Status>Locked</Status>
            <Value>{EnumValue}</Value>
        </AxQueryCompositeRange>
        <AxQueryCompositeRange>
            <Name>CompositeQueryRange2</Name>
            <DataSource>sunIntMessage</DataSource>
            <Field>MessageStatus</Field>
            <Status>Locked</Status>
            <Value>{StatusValue}</Value>
        </AxQueryCompositeRange>
    </Ranges>
</AxQuery>
```

> **Note:** Verify the exact `MessageStatus` enum element names against `sunIntMessageStatus` in the
> base SIF model before writing — the values above reflect the standard enum names.

---

## Step 18 — Workspace Tiles and Tile Menu Items

Each status tile needs two objects: a **tile** (`AxTile`) and a **display menu item** (`AxMenuItemDisplay`)
that opens the shared `sunIntMessagesByStatus` form filtered by the status query.

### Status variants

Create one tile + one menu item per row:

| Status | Tile name | Menu item name | Query | `@sunInt` tile label |
|--------|-----------|----------------|-------|----------------------|
| Cancelled | `{Prefix}Int{IntCode}MessagesCancelledTile` | `{Prefix}Int{IntCode}MessagesByStatusCancelled` | `{Prefix}Int{IntCode}MessagesCancelled` | `@sunInt:CancelledStatus` |
| Errored | `{Prefix}Int{IntCode}MessagesErroredTile` | `{Prefix}Int{IntCode}MessagesByStatusErrored` | `{Prefix}Int{IntCode}MessagesErrored` | `@sunInt:ErrorStatus` |
| Part | `{Prefix}Int{IntCode}MessagesPartTile` | `{Prefix}Int{IntCode}MessagesByStatusPart` | `{Prefix}Int{IntCode}MessagesPart` | `@sunInt:PartStatus` |
| Pending Approval | `{Prefix}Int{IntCode}MessagesPendingApprovalTile` | `{Prefix}Int{IntCode}MessagesByStatusPendingApproval` | `{Prefix}Int{IntCode}MessagesPendingApproval` | `@sunInt:PendingApprovalStatus` |
| Pending Processing | `{Prefix}Int{IntCode}MessagesPendingProcessingTile` | `{Prefix}Int{IntCode}MessagesByStatusPendingProcessing` | `{Prefix}Int{IntCode}MessagesPendingProcessing` | `@sunInt:PendingProcessingStatus` |
| Processed | `{Prefix}Int{IntCode}MessagesProcessedTile` | `{Prefix}Int{IntCode}MessagesByStatusProcessed` | `{Prefix}Int{IntCode}MessagesProcessed` | `@sunInt:ProcessedStatus` |

> **Note:** Tile labels use shared `@sunInt:` keys from the base SIF model — verify exact key names
> against the `sunInt` label file. Menu item labels are integration-specific and must be created
> in the `{Model}` label file.

### Tile template

**File:** `Metadata\{Model}\{Model}\AxTile\{TileName}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTile xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{TileName}</Name>
    <Label>{sunIntStatusLabel}</Label>
    <MenuItemName>{MenuItemName}</MenuItemName>
    <Type>Count</Type>
</AxTile>
```

### Tile menu item template

**File:** `Metadata\{Model}\{Model}\AxMenuItemDisplay\{MenuItemName}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemDisplay xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{MenuItemName}</Name>
    <Label>@{Model}:{LabelKeyForStatusMenuItem}</Label>
    <Object>sunIntMessagesByStatus</Object>
    <Query>{QueryName}</Query>
</AxMenuItemDisplay>
```

### Workspace tile

The workspace tile links to the workspace display menu item (from Step 16) rather than a status
query. Create it as a separate `AxTile` file:

**File:** `Metadata\{Model}\{Model}\AxTile\{Prefix}{IntCode}IntegrationWorkspaceTile.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTile xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}IntegrationWorkspaceTile</Name>
    <Label>@{Model}:{LabelKeyWorkspace}</Label>
    <MenuItemName>{Prefix}{IntCode}IntegrationWorkspace</MenuItemName>
    <Type>Count</Type>
</AxTile>
```

---

## Step 19 — Workspace Form

**File:** `Metadata\{Model}\{Model}\AxForm\{Prefix}{IntCode}IntegrationWorkspace.xml`

> **Rule:** The workspace form is complex. **Always copy `sun3PLIntegrationWorkspace.xml` as the
> starting point** — the `sun3PL` objects are the canonical reference for all SIF integrations.
> Rename all object references throughout the copied file to match your new integration.
> Do not create the form XML from scratch.
>
> Key references to rename inside the form XML:
> - All `{Prefix}{IntCode}` class/table/query/tile references in the copy → new equivalents
> - The `integrationType` initialisation → `sunIntIntegrationType::{EnumValue}`
> - Data source names referencing the copied message queries → new `{Prefix}{IntCode}Message*` names
>
> After renaming, validate the form XML before compiling using the
> `d365-ude-xml-validation` skill.
