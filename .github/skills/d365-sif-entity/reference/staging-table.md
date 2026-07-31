# SIF Entity — Staging Table

The staging table is the DMF staging buffer. It mirrors all entity view fields and is used
during data management import/export.

---

## Step 2 — Staging Table

**File:** `Metadata\{Model}\{Model}\AxTable\{Prefix}{IntCode}{EntityName}Staging.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTable xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}{EntityName}Staging</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// DMF staging table for {Prefix}{IntCode}{EntityName}Entity.
/// </summary>
public class {Prefix}{IntCode}{EntityName}Staging extends common
{
}
]]></Declaration>
        <Methods />
    </SourceCode>
    <Label>@{Model}:{LabelKeyForStagingTable}</Label>
    <SubscriberAccessLevel>
        <Read>Allow</Read>
    </SubscriberAccessLevel>
    <SaveDataPerCompany>No</SaveDataPerCompany>
    <SupportInheritance>No</SupportInheritance>
    <TableGroup>Staging</TableGroup>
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
        <!-- Standard DMF staging fields -->
        <AxTableField xmlns="" i:type="AxTableFieldInt64">
            <Name>DefinitionGroup</Name>
            <ExtendedDataType>DMFDefinitionGroupRecId</ExtendedDataType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldInt64">
            <Name>ExecutionId</Name>
            <ExtendedDataType>DMFExecutionId</ExtendedDataType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldEnum">
            <Name>IsSelected</Name>
            <EnumType>boolean</EnumType>
        </AxTableField>
        <AxTableField xmlns="" i:type="AxTableFieldInt64">
            <Name>TransferStatus</Name>
            <ExtendedDataType>DMFTransferStatus</ExtendedDataType>
        </AxTableField>
        <!-- Mirror all entity view fields here — same names and types as the entity view -->
    </Fields>
    <FullTextIndexes />
    <Indexes>
        <AxTableIndex>
            <Name>EntityKey</Name>
            <AllowDuplicates>Yes</AllowDuplicates>
            <Fields>
                <AxTableIndexField><DataField>DefinitionGroup</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>ExecutionId</DataField></AxTableIndexField>
                <AxTableIndexField><DataField>IsSelected</DataField></AxTableIndexField>
            </Fields>
        </AxTableIndex>
    </Indexes>
    <Mappings />
    <Relations />
    <StateMachines />
</AxTable>
```

> **Rules:**
> - `SaveDataPerCompany` must be `No` — staging data is not company-scoped.
- `TableGroup` must be `Staging` — this is the correct group for all DMF staging tables.
> - The staging table must contain the 4 standard DMF fields (`DefinitionGroup`, `ExecutionId`,
>   `IsSelected`, `TransferStatus`) plus a mirror of every field exposed on the entity view.
> - Do **not** add business logic methods to the staging table.
