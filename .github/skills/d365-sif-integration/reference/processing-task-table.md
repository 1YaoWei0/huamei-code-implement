# SIF Integration — Processing Task Table

## Step 5 — Processing Task Table

**File:** `Metadata\{Model}\{Model}\AxTable\{Prefix}Int{IntCode}MessageProcessingTask.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTable xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingTask</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessingTask</c> {IntCode} integration message processing task table.
/// </summary>
public class {Prefix}Int{IntCode}MessageProcessingTask extends common
{
}
]]></Declaration>
        <Methods />
    </SourceCode>
    <Label>@{Model}:{LabelKeyForTaskTable}</Label>
    <SubscriberAccessLevel>
        <Read>Allow</Read>
    </SubscriberAccessLevel>
    <TitleField1>ProcessId</TitleField1>
    <TitleField2>ProcessingKey</TitleField2>
    <AllowRowVersionChangeTracking>Yes</AllowRowVersionChangeTracking>
    <CreatedBy>Yes</CreatedBy>
    <CreatedDateTime>Yes</CreatedDateTime>
    <ModifiedBy>Yes</ModifiedBy>
    <ModifiedDateTime>Yes</ModifiedDateTime>
    <PrimaryIndex>ProcessIdx</PrimaryIndex>
    <SaveDataPerCompany>No</SaveDataPerCompany>
    <DeleteActions />
    <FieldGroups>
        <AxTableFieldGroup><Name>AutoReport</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoLookup</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup>
            <Name>AutoIdentification</Name>
            <AutoPopulate>Yes</AutoPopulate>
            <Fields />
        </AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoSummary</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoBrowse</Name><Fields /></AxTableFieldGroup>
    </FieldGroups>
    <Fields>
        <AxTableField xmlns="" i:type="AxTableFieldString">
            <Name>ProcessId</Name>
            <ExtendedDataType>ParmId</ExtendedDataType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldInt">
            <Name>ExecutionLevel</Name>
            <ExtendedDataType>sunIntExecutionLevel</ExtendedDataType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldInt">
            <Name>EntityId</Name>
            <ExtendedDataType>TableId</ExtendedDataType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldEnum">
            <Name>MessageDirection</Name>
            <EnumType>sunIntMessageDirection</EnumType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldContainer">
            <Name>ProcessingKey</Name>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldEnum">
            <Name>ProcessStatus</Name>
            <EnumType>BatchStatus</EnumType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldInt">
            <Name>ProcessingKeyIndexId</Name>
            <ExtendedDataType>sunIntProcessingKeyIndexId</ExtendedDataType>
        </AxTableField>
    </Fields>
    <FullTextIndexes />
    <Indexes>
        <AxTableIndex>
            <Name>ProcessIdx</Name>
            <AlternateKey>Yes</AlternateKey>
            <Fields>
                <AxTableIndexField><DataField>ProcessId</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>ExecutionLevel</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>EntityId</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>MessageDirection</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>ProcessingKeyIndexId</DataField></AxTableIndexField>
            </Fields>
        </AxTableIndex>
    </Indexes>
    <Mappings />
    <Relations />
    <StateMachines />
</AxTable>
```

> **Rules:**
> - `SaveDataPerCompany` must be `No` — processing tasks are cross-company.
> - The `ProcessIdx` alternate key is required; its fields must match exactly as shown.
> - Do **not** add a delete action — this table has no parent relation.
