# SIF Integration — Base Entity Abstract Class

## Step 6 — Base Entity Abstract Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}{IntCode}Entity_Base.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}Entity_Base</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}{IntCode}Entity_Base</c> abstract base entity class for {IntCode} integration.
/// </summary>
abstract class {Prefix}{IntCode}Entity_Base extends sunIntEntity_Base
{
    protected sunIntMessage gOutboundMessage;
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>integrationType</Name>
                <Source><![CDATA[
    /// <summary>
    /// Integration type method.
    /// </summary>
    /// <returns>sunIntIntegrationType</returns>
    public sunIntIntegrationType integrationType()
    {
        return sunIntIntegrationType::{EnumValue};
    }

]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessInboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Override process inbound message. Concrete entity classes must implement this.
    /// </summary>
    /// <returns>boolean — true if inbound processing was handled</returns>
    abstract protected boolean overrideProcessInboundMessage()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Override process outbound message. Concrete entity classes must implement this.
    /// </summary>
    /// <returns>boolean — true if outbound processing was handled</returns>
    abstract protected boolean overrideProcessOutboundMessage()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>createOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Create and persist the outbound message record. Concrete entity classes must implement this.
    /// </summary>
    abstract void createOutboundMessage()
    {
    }

]]></Source>
            </Method>
            <Method>
                <Name>syncOutboundMessageData</Name>
                <Source><![CDATA[
    /// <summary>
    /// Sync outbound message data after message creation. Override in concrete classes as needed.
    /// </summary>
    protected void syncOutboundMessageData()
    {
    }

]]></Source>
            </Method>
            <Method>
                <Name>initOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Initialises gOutboundMessage with standard defaults before insert.
    /// Call this at the start of createOutboundMessage() in concrete classes.
    /// </summary>
    protected void initOutboundMessage()
    {
        gOutboundMessage.clear();
        gOutboundMessage.EntityId              = this.entityId();
        gOutboundMessage.MessageDirection      = sunIntMessageDirection::Outbound;
        gOutboundMessage.MessageType           = sunIntMessageType::InsertUpdate;
        gOutboundMessage.OutboundDataGenerated = NoYes::Yes;
        gOutboundMessage.MessageId             = NumberSeq::newGetNum(
            NumberSeqReference::findReference(
                extendedTypeNum({Prefix}{IntCode}OutboundMessageId))).num();
        gOutboundMessage.defaultRow();
    }

]]></Source>
            </Method>
            <Method>
                <Name>insertOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Inserts gOutboundMessage. Call after syncOutboundMessageData() in concrete classes.
    /// </summary>
    protected void insertOutboundMessage()
    {
        gOutboundMessage.insert();
    }

]]></Source>
            </Method>
            <Method>
                <Name>processOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Dispatches outbound processing. Throws if overrideProcessOutboundMessage() returns false.
    /// </summary>
    protected void processOutboundMessage()
    {
        if (!this.overrideProcessOutboundMessage())
        {
            throw error(strFmt("@sunInt:OutboundMessageServiceProcessingNotImplemented",
                this.integrationType(), this.entityName()));
        }
    }

]]></Source>
            </Method>
            <Method>
                <Name>createOutboundIntegrationGatewayQueue</Name>
                <Source><![CDATA[
    /// <summary>
    /// Hook for Gateway Queue outbound processing. Override in concrete entity classes that use
    /// OutboundProcessingMethod = IntegrationGatewayQueue. Called by the integration's
    /// OutboundQueueProcessor.parseByEntity(). Leave empty if not using gateway queue processing.
    /// </summary>
    public void createOutboundIntegrationGatewayQueue()
    {
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rules:**
> - The class must be `abstract` — it is never instantiated directly.
> - Concrete per-entity classes extend this base and implement all `abstract` methods.
> - `gOutboundMessage` is declared here so all concrete classes share the same outbound message variable.
> - `createOutboundIntegrationGatewayQueue()` is a **public void** stub — only override it in
>   concrete classes when using the Gateway Queue outbound processing method. Leave empty otherwise.
