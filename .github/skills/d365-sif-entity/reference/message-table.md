# SIF Entity — Message Table

The message table stores the flattened payload for one message record. It has a foreign key
relation to `sunIntMessage` via a `Message` field (RecId).

---

## Step 1 — Message Table

**File:** `Metadata\{Model}\{Model}\AxTable\{Prefix}{IntCode}{EntityName}Message.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTable xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}{EntityName}Message</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}{IntCode}{EntityName}Message</c> {EntityName} message table.
/// </summary>
public class {Prefix}{IntCode}{EntityName}Message extends common
{
}
]]></Declaration>
        <Methods />
    </SourceCode>
    <Label>@{Model}:{LabelKeyForMessageTable}</Label>
    <SubscriberAccessLevel>
        <Read>Allow</Read>
    </SubscriberAccessLevel>
    <TitleField1>{PrimaryKeyField1}</TitleField1>
    <TitleField2>{PrimaryKeyField2}</TitleField2>
    <AllowRowVersionChangeTracking>Yes</AllowRowVersionChangeTracking>
    <CreatedBy>Yes</CreatedBy>
    <CreatedDateTime>Yes</CreatedDateTime>
    <ModifiedBy>Yes</ModifiedBy>
    <ModifiedDateTime>Yes</ModifiedDateTime>
    <PrimaryIndex>{EntityName}Idx</PrimaryIndex>
    <ReplacementKey>{EntityName}Idx</ReplacementKey>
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
        <AxTableFieldGroup>
            <Name>pacGroup</Name>
            <Fields>
                <!-- Add all payload fields here -->
                <AxTableFieldGroupField><DataField>Message</DataField></AxTableFieldGroupField>
                <!-- ... additional fields ... -->
            </Fields>
        </AxTableFieldGroup>
    </FieldGroups>
    <Fields>
        <!-- FK to sunIntMessage -->
        <AxTableField xmlns="" i:type="AxTableFieldInt64">
            <Name>Message</Name>
            <ExtendedDataType>RefRecId</ExtendedDataType>
            <Mandatory>Yes</Mandatory>
        </AxTableField>
        <!-- Payload fields — use appropriate EDTs or base types -->
        <!-- Example: -->
        <!-- <AxTableField xmlns="" i:type="AxTableFieldString">
            <Name>{FieldName}</Name>
            <StringSize>{N}</StringSize>
        </AxTableField> -->
    </Fields>
    <FullTextIndexes />
    <Indexes>
        <AxTableIndex>
            <Name>{EntityName}Idx</Name>
            <AlternateKey>Yes</AlternateKey>
            <Fields>
                <AxTableIndexField><DataField>Message</DataField></AxTableIndexField>
                <!-- Add additional natural key fields that make the record unique per message -->
            </Fields>
        </AxTableIndex>
    </Indexes>
    <Mappings />
    <Relations>
        <AxTableRelation>
            <Name>sunIntMessage</Name>
            <RelatedTable>sunIntMessage</RelatedTable>
            <RelatedTableCardinality>ZeroOne</RelatedTableCardinality>
            <RelationshipType>Association</RelationshipType>
            <Constraints>
                <AxTableRelationConstraint xmlns="" i:type="AxTableRelationConstraintField">
                    <Name>Message</Name>
                    <Field>Message</Field>
                    <RelatedField>RecId</RelatedField>
                </AxTableRelationConstraint>
            </Constraints>
        </AxTableRelation>
    </Relations>
    <StateMachines />
</AxTable>
```

> **Rules:**
> - The `Message` field (RefRecId FK to `sunIntMessage.RecId`) is **mandatory** on every message table.
> - There is **no cascade delete** on the relation — leave `<DeleteActions />` empty.
> - Use `ReplacementKey` set to the primary index so the table appears correctly in lookups.
> - Add all payload fields that need to be exchanged between D365 and the external system.
>   Field names are typically short WMS-style codes (e.g. `VMVNDR`, `O3CASN`) derived from the
>   external system's flat-file or API spec.
