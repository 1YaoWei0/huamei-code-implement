# SIF File Type — Outbound Processor Class

## Step 6 — Abstract Outbound Processor Class

Create the base class for outbound file generation. This class holds the shared file-creation logic.

**File:** `Metadata\{Model}\{ModelSubfolder}\AxClass\{Prefix}SunIntGatewayParseOutbound_{FileTypeName}.xml`

> If you only have one entity that will ever use this file type, you can make this class concrete
> (non-abstract) and implement everything here. Use abstract when multiple entities share the file
> format but differ in what data they write.

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}SunIntGatewayParseOutbound_{FileTypeName}</Name>
  <SourceCode>
    <Declaration><![CDATA[
/// <summary>
/// Base outbound file generator for the {FileTypeName} format
/// </summary>
abstract class {Prefix}SunIntGatewayParseOutbound_{FileTypeName} extends {Prefix}SunIntGatewayParseOutbound
{
    Map gFieldIdStartPositionMap, gFieldIdLengthMap, gFieldIdPadCharMap;
    List gFieldOrderIdList;
}
]]></Declaration>
    <Methods>
      <Method>
        <Name>generateFileName</Name>
        <Source><![CDATA[
    /// <summary>
    /// Derives the output filename using the MessageId from the first record.
    /// Called by the base class run() before processMessages().
    /// Override in a concrete subclass if a different naming strategy is needed.
    /// </summary>
    public void generateFileName()
    {
        // Default: filename is derived per-record from the first InProcess message.
        // gFileName is set inside deriveFileName() during processMessages().
        // Leave this method empty unless you need to compute the filename before
        // iterating records (e.g. from a number sequence or fixed name).
    }
]]></Source>
      </Method>
      <Method>
        <Name>initFieldMaps</Name>
        <Source><![CDATA[
    /// <summary>
    /// Build field-order and position maps from parse sequence configuration
    /// </summary>
    protected void initFieldMaps(DictTable _dictTable)
    {
        sunIntGatewayParseSequence       parseSequence;
        sunIntGatewayParseSequenceFields parseSequenceFields;

        gFieldIdStartPositionMap = new Map(Types::Integer, Types::Integer);
        gFieldIdLengthMap        = new Map(Types::Integer, Types::Integer);
        gFieldOrderIdList        = new List(Types::Integer);
        gFieldIdPadCharMap       = new Map(Types::Integer, Types::String);

        select firstonly parseSequence
            where parseSequence.IntegrationId == gInterfaceMapping.IntegrationId;

        while select parseSequenceFields
            order by parseSequenceFields.{Prefix}{FileTypeName}FieldStartPosition asc
            where parseSequenceFields.GatewayParseSequenceId == parseSequence.RecId
               && parseSequenceFields.{Prefix}{FileTypeName}FieldLength > 0
        {
            FieldId lCurrentField = _dictTable.fieldName2Id(parseSequenceFields.InternalFieldName);
            gFieldIdLengthMap.insert(lCurrentField,        parseSequenceFields.{Prefix}{FileTypeName}FieldLength);
            gFieldIdStartPositionMap.insert(lCurrentField, parseSequenceFields.{Prefix}{FileTypeName}FieldStartPosition);
            gFieldOrderIdList.addEnd(lCurrentField);
            gFieldIdPadCharMap.insert(lCurrentField,       parseSequenceFields.{Prefix}{FileTypeName}FilePadChar);
        }
    }
]]></Source>
      </Method>
      <Method>
        <Name>processMessages</Name>
        <Source><![CDATA[
    /// <summary>
    /// Loop through InProcess outbound records for this entity and write fixed-width lines.
    /// Calls deriveFileName() from the first record to set gFileName before committing.
    /// Always populates gStream — createOutboundQueueRecord() reads it to upload the file.
    /// </summary>
    public void processMessages()
    {
        DictTable lDictTable = new DictTable(gEntitySetup.EntityId);
        if (!lDictTable)
        {
            return;
        }

        FieldId lEntityIdField         = lDictTable.fieldName2Id(fieldStr(sunIntMessage, EntityId));
        FieldId lMessageDirectionField = lDictTable.fieldName2Id(fieldStr(sunIntMessage, MessageDirection));
        FieldId lMessageStatusField    = lDictTable.fieldName2Id(fieldStr(sunIntMessage, MessageStatus));
        Common  lEntity                = lDictTable.makeRecord();

        this.initFieldMaps(lDictTable);

        str line = '';

        while select lEntity
            where lEntity.(lEntityIdField)         == gEntitySetup.EntityId
               && lEntity.(lMessageDirectionField) == sunIntMessageDirection::Outbound
               && lEntity.(lMessageStatusField)    == sunIntMessageStatus::InProcess
        {
            this.deriveFileName(lEntity, lDictTable);

            str padChar;
            ListEnumerator lEnumerator = gFieldOrderIdList.getEnumerator();
            while (lEnumerator.moveNext())
            {
                padChar = gFieldIdPadCharMap.lookup(lEnumerator.current());
                padChar = padChar == '' ? ' ' : padChar;
                line   += strLFix(any2Str(lEntity.(lEnumerator.current())),
                                  gFieldIdLengthMap.lookup(lEnumerator.current()),
                                  padChar);
            }
            line += "\n";
        }

        System.Byte[] lFileLines = new System.Text.UTF8Encoding(true).GetBytes(line);
        gStream = new System.IO.MemoryStream(lFileLines);
    }
]]></Source>
      </Method>
      <Method>
        <Name>deriveFileName</Name>
        <Source><![CDATA[
    /// <summary>
    /// Sets gFileName from the first record's MessageId if not already set.
    /// Falls back to a timestamp-based name if field resolution fails.
    /// Only runs once per file (returns immediately if gFileName is already set).
    /// </summary>
    protected void deriveFileName(Common _entity, DictTable _dictTable)
    {
        if (gFileName != '')
        {
            return;
        }

        try
        {
            gFileName = strFmt('%1.txt',
                strRFix(subStr(_entity.(_dictTable.fieldName2Id('MessageId')),
                    strLen(_entity.(_dictTable.fieldName2Id('MessageId'))), -8), 8, '0'));
        }
        catch
        {
            str runTime = date2Str(systemDateGet(), 321,
                DateDay::Digits2, DateSeparator::None,
                DateMonth::Digits2, DateSeparator::None,
                DateYear::Digits4);
            gFileName = strFmt('%1.txt', runTime);
        }
    }
]]></Source>
      </Method>
    </Methods>
  </SourceCode>
</AxClass>
```

---

## Extended Example — Filename Prefix from Interface Mapping Config

For integrations where the filename prefix is configurable per interface mapping, you can extend
the `sunIntInterfaceMappings` table (Step 9 in `optional-extensions.md`) to add a
`{Prefix}FileNamePrefix` field, then override `deriveFileName()` to use it.

This is an example of the kind of integration-specific customisation that can be layered on top
of the base template. The agent should consider whether the integration requires configurable
filename patterns before choosing this approach.

```xpp
    // Extended deriveFileName — requires {Prefix}FileNamePrefix on sunIntInterfaceMappings (Step 9)
    protected void deriveFileName(Common _entity, DictTable _dictTable)
    {
        if (gFileName != '')
        {
            return;
        }

        try
        {
            if (gInterfaceMapping.InternalFieldName != '')
            {
                // Use a specific entity field value as the filename suffix
                gFileName = strFmt('%1%2.txt',
                    gInterfaceMapping.{Prefix}FileNamePrefix,
                    strRFix(subStr(_entity.(_dictTable.fieldName2Id(gInterfaceMapping.InternalFieldName)),
                        strLen(_entity.(_dictTable.fieldName2Id(gInterfaceMapping.InternalFieldName))), -8), 8, '0'));
            }
            else
            {
                // Fall back to MessageId as the suffix
                gFileName = strFmt('%1%2.txt',
                    gInterfaceMapping.{Prefix}FileNamePrefix,
                    strRFix(subStr(_entity.(_dictTable.fieldName2Id('MessageId')),
                        strLen(_entity.(_dictTable.fieldName2Id('MessageId'))), -8), 8, '0'));
            }
        }
        catch
        {
            str runTime = date2Str(systemDateGet(), 321,
                DateDay::Digits2, DateSeparator::None,
                DateMonth::Digits2, DateSeparator::None,
                DateYear::Digits4);
            gFileName = strFmt('%1%2.txt', gInterfaceMapping.{Prefix}FileNamePrefix, runTime);
        }
    }
```

> **When to use this pattern:** When the output filename must carry a configurable prefix that
> operations staff can set per interface mapping in the SIF UI. Requires adding
> `{Prefix}FileNamePrefix` to `sunIntInterfaceMappings` via Step 9 before this compiles.

