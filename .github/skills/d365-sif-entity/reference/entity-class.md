# SIF Entity — Entity Implementation Class

The entity class implements `{Prefix}{IntCode}Entity_Base` and contains all business logic for
processing messages for this entity.

---

## Step 4 — Entity Implementation Class

---

### 4a — Outbound Entity Class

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
/// <c>{Prefix}{IntCode}Entity_{EntityName}</c> {EntityName} integration entity class.
/// </summary>
public class {Prefix}{IntCode}Entity_{EntityName} extends {Prefix}{IntCode}Entity_Base
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>entityName</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the DMF entity name used to route messages.
    /// </summary>
    public DataEntityName entityName()
    {
        return dataEntityViewStr({Prefix}{IntCode}{EntityName}Entity);
    }
]]></Source>
            </Method>
            <Method>
                <Name>entityId</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the table ID of the entity view — used as the EntityId on sunIntMessage records.
    /// </summary>
    public TableId entityId()
    {
        return tableNum({Prefix}{IntCode}{EntityName}Entity);
    }
]]></Source>
            </Method>
            <Method>
                <Name>entityCategory</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the entity category. Use Document for transactional data, Master for reference data.
    /// </summary>
    public EntityCategory entityCategory()
    {
        return EntityCategory::Document;
    }
]]></Source>
            </Method>
            <Method>
                <Name>canProcessInbound</Name>
                <Source><![CDATA[
    /// <summary>
    /// Outbound-only entity — inbound processing is not supported.
    /// </summary>
    public boolean canProcessInbound()
    {
        return false;
    }
]]></Source>
            </Method>
            <Method>
                <Name>processInboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Not implemented — this is an outbound-only entity.
    /// </summary>
    protected void processInboundMessage()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessInboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Inbound processing is not supported for this entity.
    /// </summary>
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
    /// Standard outbound processing is handled by the SIF framework pipeline.
    /// Return false to use the default framework path.
    /// </summary>
    protected boolean overrideProcessOutboundMessage()
    {
        return false;
    }
]]></Source>
            </Method>
            <Method>
                <Name>processingKey</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the field IDs that form the composite processing key for this entity.
    /// These must match the fields used as the EntityKey on the data entity view.
    /// Add one fieldNum() entry per natural key field — there may be more than one.
    /// </summary>
    public container processingKey()
    {
        return [fieldNum({Prefix}{IntCode}{EntityName}Entity, Message),
                fieldNum({Prefix}{IntCode}{EntityName}Entity, {NaturalKeyField1})
                // fieldNum({Prefix}{IntCode}{EntityName}Entity, {NaturalKeyField2}), // add more if needed
               ];
    }
]]></Source>
            </Method>
            <Method>
                <Name>createOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Entry point for outbound message creation. Called by the message processing class.
    /// Implement the business logic to build and persist the outbound payload here.
    /// </summary>
    public void createOutboundMessage()
    {
        this.create{EntityName}Message();
    }
]]></Source>
            </Method>
            <Method>
                <Name>create{EntityName}Message</Name>
                <Source><![CDATA[
    /// <summary>
    /// Builds the outbound {EntityName} payload.
    /// Pattern:
    ///   1. Query the source D365 records to export.
    ///   2. Call this.initOutboundMessage() once to create the parent sunIntMessage record.
    ///   3. Call this.insertOutboundMessage() to persist the parent.
    ///   4. Build message detail records and insert using RecordInsertList for performance.
    /// </summary>
    protected void create{EntityName}Message()
    {
        RecordInsertList msgList = new RecordInsertList(tableNum({Prefix}{IntCode}{EntityName}Message));

        ttsbegin;

        // TODO: Query source records, e.g.:
        // {SourceTable} sourceRecord;
        // while select sourceRecord where sourceRecord.{FilterField} == {FilterValue}
        // {
        //     if (!gOutboundMessage.RecId)
        //     {
        //         this.initOutboundMessage();
        //         this.insertOutboundMessage();
        //     }
        //     this.init{EntityName}MessageRecord(sourceRecord, msgList);
        // }

        msgList.insertDatabase();
        ttscommit;
    }
]]></Source>
            </Method>
            <Method>
                <Name>init{EntityName}MessageRecord</Name>
                <Source><![CDATA[
    /// <summary>
    /// Populates a single {Prefix}{IntCode}{EntityName}Message record and adds it to the insert list.
    /// Called once per source record inside create{EntityName}Message().
    /// </summary>
    /// <param name = "_{sourceParam}">Source record from D365</param>
    /// <param name = "_msgList">RecordInsertList for bulk insert</param>
    protected void init{EntityName}MessageRecord({SourceTable} _{sourceParam}, RecordInsertList _msgList)
    {
        {Prefix}{IntCode}{EntityName}Message msg;
        msg.clear();
        msg.Message = gOutboundMessage.RecId;
        // TODO: map source fields to msg fields
        _msgList.add(msg);
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

---

### 4b — Inbound Entity Class

For inbound entities the main implementation point is `processInboundMessage()`. The
`createOutboundMessage()` method is left empty.

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}INT{IntCode}Entity_{EntityName}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}INT{IntCode}Entity_{EntityName}</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}INT{IntCode}Entity_{EntityName}</c> {EntityName} inbound integration entity class.
/// </summary>
internal final class {Prefix}INT{IntCode}Entity_{EntityName} extends {Prefix}{IntCode}Entity_Base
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
        return EntityCategory::Document;
    }
]]></Source>
            </Method>
            <Method>
                <Name>processingKey</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the field IDs that form the composite processing key.
    /// Must match the EntityKey fields on the data entity view.
    /// Add one fieldNum() entry per natural key field — there may be more than one.
    /// </summary>
    public container processingKey()
    {
        return [fieldNum({Prefix}{IntCode}{EntityName}Entity, Message),
                fieldNum({Prefix}{IntCode}{EntityName}Entity, {NaturalKeyField1})
                // fieldNum({Prefix}{IntCode}{EntityName}Entity, {NaturalKeyField2}), // add more if needed
               ];
    }
]]></Source>
            </Method>
            <Method>
                <Name>createOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Not used for inbound-only entities.
    /// </summary>
    public void createOutboundMessage()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>processOutboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Not used for inbound-only entities.
    /// </summary>
    protected void processOutboundMessage()
    {
        super();
    }
]]></Source>
            </Method>
            <Method>
                <Name>processInboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Main business logic for processing a received {EntityName} message from the external system.
    /// The framework populates {Prefix}{IntCode}{EntityName}Message records before calling this.
    /// Iterate those records and apply the necessary D365 updates.
    /// </summary>
    protected void processInboundMessage()
    {
        {Prefix}{IntCode}{EntityName}Message message;

        ttsbegin;

        while select message
            where message.Message == intMessage.RecId
        {
            // TODO: implement D365 record creation/update logic
            // this.process{EntityName}Record(message);
        }

        ttscommit;
    }
]]></Source>
            </Method>
            <Method>
                <Name>syncOutboundMessageData</Name>
                <Source><![CDATA[
    protected void syncOutboundMessageData()
    {
    }
]]></Source>
            </Method>
            <Method>
                <Name>overrideProcessInboundMessage</Name>
                <Source><![CDATA[
    /// <summary>
    /// Inbound processing is handled directly by processInboundMessage() — no override needed.
    /// </summary>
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
    /// Outbound processing is not supported for this entity.
    /// </summary>
    protected boolean overrideProcessOutboundMessage()
    {
        return false;
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```
