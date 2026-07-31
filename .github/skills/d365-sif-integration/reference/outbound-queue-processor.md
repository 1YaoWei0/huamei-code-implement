# SIF Integration — Outbound Queue Processor Extension (Optional)

## Step 14b — (Optional) Outbound Queue Processor CoC Extension

Some integrations use the **Integration Gateway Queue** outbound processing method. When entities
use `OutboundProcessingMethod = IntegrationGatewayQueue`, the SIF base processing class calls
`new sunIntOutboundQueueProcessor(intEntitySetup).execute()`. Routing to the correct file-type
processor or entity-specific logic is done via a **Chain of Command extension** on
`sunIntOutboundQueueProcessor` that overrides `parseByDataType()` and/or `parseByEntity()`.

**Create only if one or more entities will use `OutboundProcessingMethod = IntegrationGatewayQueue`.**

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Class_sunIntOutboundQueueProcessor_Extension.xml`

> **Important:** This is a **shared extension file** — if it already exists for this model (added
> by another integration or file type), read the current file first and add new `case` blocks
> inside the existing methods. Never recreate the file. Always call `next parseByDataType()` /
> `next parseByEntity()` at the top of each CoC method — only once per method.

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Class_sunIntOutboundQueueProcessor_Extension</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// CoC extension on sunIntOutboundQueueProcessor to route outbound gateway queue processing
/// for {IntCode} entities and file types.
/// </summary>
[ExtensionOf(classStr(sunIntOutboundQueueProcessor))]
final class {Prefix}Class_sunIntOutboundQueueProcessor_Extension
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>parseByDataType</Name>
                <Source><![CDATA[
    /// <summary>
    /// Routes outbound processing by file type for {IntCode} integrations.
    /// Add a case for each file type that uses gateway queue outbound processing.
    /// </summary>
    protected void parseByDataType()
    {
        next parseByDataType();

        switch (gInterfaceMapping.OutboundParseType)
        {
            // {IntTicket} {Author} - {Date} begin
            case (sunIntInterfaceDataType::{FileTypeName}):
                parseTypeFound = true;
                {Prefix}SunIntGatewayParseOutbound processor =
                    new {Prefix}SunIntGatewayParseOutbound_{FileTypeName}(gInterfaceMapping, gEntitySetup);
                processor.run();
                break;
            // {IntTicket} {Author} - {Date} end
        }
    }
]]></Source>
            </Method>
            <Method>
                <Name>parseByEntity</Name>
                <Source><![CDATA[
    /// <summary>
    /// Routes outbound processing by entity for {IntCode} integrations.
    /// Use this instead of (or alongside) parseByDataType() when entities need
    /// entity-specific file generation logic. parseByEntity() takes precedence.
    /// </summary>
    protected void parseByEntity()
    {
        next parseByEntity();

        switch (gEntitySetup.EntityId)
        {
            // {IntTicket} {Author} - {Date} begin
            case tableNum({Prefix}{IntCode}{EntityName}Entity):
                parseTypeFound = true;
                {Prefix}SunIntGatewayParseOutbound processor =
                    new {Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}(gInterfaceMapping, gEntitySetup);
                processor.run();
                break;
            // {IntTicket} {Author} - {Date} end
        }
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rules:**
> - **Only include the method(s) you need.** If all entities share the same file-type processor,
>   only override `parseByDataType()`. If entities need entity-specific logic, only override
>   `parseByEntity()` (or both).
> - **`next` must be called first** in each CoC method — do not add it more than once per method.
> - **`parseByEntity()` takes precedence** over `parseByDataType()` — an entity case in
>   `parseByEntity()` short-circuits the data-type routing for that entity.
> - **`{Prefix}SunIntGatewayParseOutbound`** is the per-model abstract base for all outbound file
>   processors. Use it as the variable type; instantiate the concrete file-type or entity-specific
>   subclass.
> - Each entity handled here must implement `createOutboundIntegrationGatewayQueue()` in its
>   concrete entity class (see `gateway-queue-entity-class.md` in `create-sif-entity`).
> - `gEntitySetup` and `gInterfaceMapping` are inherited from `sunIntOutboundQueueProcessor` —
>   do not redeclare them.

