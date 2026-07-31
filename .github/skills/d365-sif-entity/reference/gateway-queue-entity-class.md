# SIF Entity — Gateway Queue Outbound Entity Class

Use this pattern instead of **Step 4a** when the entity's `OutboundProcessingMethod` is set to
`IntegrationGatewayQueue` in `sunIntEntitySetup`. Used by ECOMM and ACCTG entities.

In this pattern:
- `overrideProcessOutboundMessage()` returns `true` and calls `createOutboundIntegrationGatewayQueue()`
- `createOutboundIntegrationGatewayQueue()` (public, overrides the base stub) contains the payload logic
- `createOutboundMessage()` remains empty — the gateway queue path does not use the message table pattern

The core engine's **Outbound Queue Processor** (`{Prefix}Int{IntCode}OutboundQueueProcessor`) must
also have a `parseByEntity()` case for this entity (see `create-sif-integration` Step 14b).

---

## Step 4c — Gateway Queue Outbound Entity Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}{IntCode}Entity_{EntityName}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}Entity_{EntityName}</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}{IntCode}Entity_{EntityName}</c> {EntityName} gateway queue outbound entity.
/// </summary>
class {Prefix}{IntCode}Entity_{EntityName} extends {Prefix}{IntCode}Entity_Base
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>entityName</Name>
                <Source><![CDATA[
    public DataEntityName entityName()
    {
        return dataEntityViewStr({Prefix}{IntCode}{EntityName}Entity);
    }
]]></Source>
            </Method>
            <Method>
                <Name>entityId</Name>
                <Source><![CDATA[
    public TableId entityId()
    {
        return tableNum({Prefix}{IntCode}{EntityName}Entity);
    }
]]></Source>
            </Method>
            <Method>
                <Name>entityCategory</Name>
                <Source><![CDATA[
    public EntityCategory entityCategory()
    {
        return EntityCategory::Master;   // or Document — match the entity view EntityCategory
    }
]]></Source>
            </Method>
            <Method>
                <Name>processingKey</Name>
                <Source><![CDATA[
    public container processingKey()
    {
        return [fieldNum({Prefix}{IntCode}{EntityName}Entity, MessageId)];
        // Adjust to match the entity view's EntityKey fields
    }
]]></Source>
            </Method>
            <Method>
                <Name>canProcessInbound</Name>
                <Source><![CDATA[
    public boolean canProcessInbound()
    {
        return false;
    }
]]></Source>
            </Method>
            <Method>
                <Name>processInboundMessage</Name>
                <Source><![CDATA[
    protected void processInboundMessage()
    {
        // Not used — outbound only
    }
]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessInboundMessage</Name>
                <Source><![CDATA[
    protected boolean overrideProcessInboundMessage()
    {
        return false;
    }
]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Triggers gateway queue creation and returns true to signal the base class
    /// that outbound processing has been handled.
    /// </summary>
    protected boolean overrideProcessOutboundMessage()
    {
        this.createOutboundIntegrationGatewayQueue();
        return true;
    }
]]></Source>
            </Method>
            <Method>
                <Name>createOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Not used in the gateway queue pattern.
    /// Payload is built in createOutboundIntegrationGatewayQueue() instead.
    /// </summary>
    public void createOutboundMessage()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>createOutboundIntegrationGatewayQueue</Name>
                <Source><![CDATA[
    /// <summary>
    /// Builds the {EntityName} payload and submits it to the SIF integration gateway queue.
    /// Called by {Prefix}Int{IntCode}OutboundQueueProcessor.parseByEntity().
    ///
    /// Pattern:
    ///   1. Query source D365 records.
    ///   2. Build {Prefix}{IntCode}{EntityName}Message records.
    ///   3. Submit to the SIF gateway queue via the framework.
    /// </summary>
    public void createOutboundIntegrationGatewayQueue()
    {
        // TODO: implement payload creation and gateway queue submission
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rules for Gateway Queue pattern:**
> - `overrideProcessOutboundMessage()` must return `true` — this tells the base processing pipeline
>   that outbound is handled; returning `false` would throw an error.
> - `createOutboundMessage()` must be present but empty — the base class declares it abstract.
> - The entity's `sunIntEntitySetup` record must have `OutboundProcessingMethod = IntegrationGatewayQueue`.
> - The core engine's `{Prefix}Int{IntCode}OutboundQueueProcessor.parseByEntity()` must have a
>   `case tableNum({Prefix}{IntCode}{EntityName}Entity)` block calling `createOutboundIntegrationGatewayQueue()`.
> - This pattern does **not** update `validate{IntCode}IntegrationDirection()` in the helper — the
>   queue processor handles direction enforcement implicitly.
