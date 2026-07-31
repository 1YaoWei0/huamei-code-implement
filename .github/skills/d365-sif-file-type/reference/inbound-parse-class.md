# SIF File Type — Inbound Parse Class

## Step 4 — Inbound Parse Class

Create a class extending `sunIntGatewayParse_FlatFile` (or a subclass of it if you already have one). Override only the methods you need to change.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxClass\{Prefix}IntGatewayParse_{FileTypeName}.xml`

### Key method overrides

| Method | Purpose | Override when... |
|--------|---------|-----------------|
| `initFlatFileProperties()` | Set `gFileRowDelimiter`, `gFileColumnDelimiter`, `gTextQualifier` | Your file uses non-standard delimiters |
| `initParseSequenceFieldsMap()` | Build maps from `sunIntGatewayParseSequenceFields` for field layout | You added custom descriptor fields in Step 3 |
| `insertColumns(str _rowToInsert)` | Write column values to `gStagingTable` | Fixed-width/position-based format |
| `processColumns()` | Drive the per-row loop; set header vs. detail processing | Need to skip/group rows |
| `setBaseStageFields()` | Set `MessageId`, `MessageDirection`, `MessageType`, `DefinitionGroup`, `ExecutionId` on staging | Need to share one MessageId across all rows |
| `initMessageId()` | Generate the message ID for all rows in the file | Using filename or first-row value as key |

### Template — Fixed-width (FW pattern)

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}IntGatewayParse_{FileTypeName}</Name>
  <SourceCode>
    <Declaration><![CDATA[
/// <summary>
/// Inbound parser for {FileTypeName} flat-file format
/// </summary>
class {Prefix}IntGatewayParse_{FileTypeName} extends sunIntGatewayParse_FlatFile
{
    protected Map gFieldStartMap, gFieldLengthMap;
    sunIntMessageId gMessageId;
}
]]></Declaration>
    <Methods>
      <Method>
        <Name>initFlatFileProperties</Name>
        <Source><![CDATA[
    protected void initFlatFileProperties()
    {
        gFileRowDelimiter    = DMFDataSourceProperties::delimiter(DMFDelimiter::CRLF);
        gFileColumnDelimiter = '';
        gTextQualifier       = '"';
    }
]]></Source>
      </Method>
      <Method>
        <Name>initParseSequenceFieldsMap</Name>
        <Source><![CDATA[
    /// <summary>
    /// Build position-based field maps from parse sequence configuration
    /// </summary>
    protected void initParseSequenceFieldsMap()
    {
        sunIntGatewayParseSequence parseSequence;
        sunIntGatewayParseSequenceFields parseSequenceFields;

        gFieldStartMap  = new Map(Types::String, Types::Integer);
        gFieldLengthMap = new Map(Types::String, Types::Integer);

        select firstonly parseSequence
            where parseSequence.IntegrationId == gInterfaceMappings.IntegrationId;

        while select parseSequenceFields
            where parseSequenceFields.GatewayParseSequenceId == parseSequence.RecId
               && parseSequenceFields.{Prefix}{FileTypeName}FieldLength > 0
        {
            gFieldLengthMap.insert(parseSequenceFields.InternalFieldName,
                                   parseSequenceFields.{Prefix}{FileTypeName}FieldLength);
            gFieldStartMap.insert(parseSequenceFields.InternalFieldName,
                                  parseSequenceFields.{Prefix}{FileTypeName}FieldStartPosition);
        }
    }
]]></Source>
      </Method>
      <Method>
        <Name>insertColumns</Name>
        <Source><![CDATA[
    protected void insertColumns(str _rowToInsert)
    {
        gStagingTable.clear();
        if (_rowToInsert)
        {
            MapEnumerator fieldEnumerator = gFieldStartMap.getEnumerator();
            while (fieldEnumerator.moveNext())
            {
                FieldName internalField = fieldEnumerator.currentKey();
                int fieldLength         = gFieldLengthMap.lookup(internalField);
                str fieldValue          = subStr(_rowToInsert, fieldEnumerator.currentValue() + 1, fieldLength);
                str translatedValue     = this.performFieldTranslation(internalField, fieldValue);
                this.addStagingFieldValue(internalField, translatedValue);
            }
            this.setBaseStageFields();
            gStagingRecordInsertList.add(gStagingTable);
        }
    }
]]></Source>
      </Method>
      <Method>
        <Name>processColumns</Name>
        <Source><![CDATA[
    protected void processColumns()
    {
        ListEnumerator rowListEnumerator = rowList.getEnumerator();
        this.initMessageId();

        while (rowListEnumerator.moveNext())
        {
            this.insertColumns(rowListEnumerator.current());
        }
    }
]]></Source>
      </Method>
      <Method>
        <Name>setBaseStageFields</Name>
        <Source><![CDATA[
    protected void setBaseStageFields()
    {
        gStagingTable.(fieldName2Id(gStagingTable.TableId, identifierStr(MessageId)))        = gMessageId;
        gStagingTable.(fieldName2Id(gStagingTable.TableId, identifierStr(MessageDirection))) = sunIntMessageDirection::Inbound;
        gStagingTable.(fieldName2Id(gStagingTable.TableId, identifierStr(MessageType)))      = sunIntMessageType::InsertUpdate;
        gStagingTable.(fieldName2Id(gStagingTable.TableId, identifierStr(DefinitionGroup)))  = gDMFDefinitionGroup.DefinitionGroupName;
        gStagingTable.(fieldName2Id(gStagingTable.TableId, identifierStr(ExecutionId)))      = gDMFDefinitionGroup.DefinitionGroupName;
    }
]]></Source>
      </Method>
      <Method>
        <Name>initMessageId</Name>
        <Source><![CDATA[
    /// <summary>
    /// Derive a message ID from the filename (strip extension)
    /// </summary>
    protected void initMessageId()
    {
        gMessageId = subStr(gGatewayQueue.Filename, 0,
            strFind(gGatewayQueue.Filename, '.', 0, strLen(gGatewayQueue.Filename)) - 1);
    }
]]></Source>
      </Method>
    </Methods>
  </SourceCode>
</AxClass>
```

> For delimiter-based formats (CSV, tab-delimited, etc.) you typically only need to override `initFlatFileProperties()`. For JSON, extend `sunIntGatewayParse_Json` instead and override `processJsonObject()`.
