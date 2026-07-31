# SIF Entity — Data Entity View

The entity view is the DMF entity used by the SIF framework to process messages. It joins the
message table with the SIF message record. **The join data source differs between directions.**

---

## Step 3 — Data Entity View

**File:** `Metadata\{Model}\{Model}\AxDataEntityView\{Prefix}{IntCode}{EntityName}Entity.xml`

---

### 3a — Outbound Entity View (D365 → External)

Primary SIF data source: **`sunIntMessage`** (the raw table, not the entity).

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxDataEntityView xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}{EntityName}Entity</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}{IntCode}{EntityName}Entity</c> {EntityName} data entity view.
/// </summary>
public class {Prefix}{IntCode}{EntityName}Entity extends common
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>mapEntityToDataSource</Name>
                <Source><![CDATA[
    /// <summary>
    /// Sets EntityId on the sunIntMessage record so the SIF framework can route messages correctly.
    /// </summary>
    public void mapEntityToDataSource(DataEntityRuntimeContext _entityCtx,
        DataEntityDataSourceRuntimeContext _dataSourceCtx)
    {
        super(_entityCtx, _dataSourceCtx);

        switch (_dataSourceCtx.name())
        {
            case identifierStr(sunIntMessage):
                sunIntMessage intMessage = _dataSourceCtx.getBuffer();
                intMessage.EntityId = this.TableId;
                break;
        }
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
    <Label>@{Model}:{LabelKeyForEntity}</Label>
    <SubscriberAccessLevel>
        <Read>Allow</Read>
    </SubscriberAccessLevel>
    <DataManagementEnabled>Yes</DataManagementEnabled>
    <DataManagementStagingTable>{Prefix}{IntCode}{EntityName}Staging</DataManagementStagingTable>
    <EntityCategory>Document</EntityCategory>
    <IsPublic>Yes</IsPublic>
    <PrimaryKey>EntityKey</PrimaryKey>
    <PublicCollectionName>{PluralPublicName}</PublicCollectionName>
    <PublicEntityName>{SingularPublicName}</PublicEntityName>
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
            <Name>MandatoryIntegrationFields</Name>
            <Fields>
                <AxTableFieldGroupField><DataField>MessageDirection</DataField></AxTableFieldGroupField>
                <AxTableFieldGroupField><DataField>MessageId</DataField></AxTableFieldGroupField>
                <AxTableFieldGroupField><DataField>MessageType</DataField></AxTableFieldGroupField>
                <!-- Add the natural key fields for this entity here -->
            </Fields>
        </AxTableFieldGroup>
    </FieldGroups>
    <Fields>
        <!-- Fields from sunIntMessage (mandatory set) -->
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>EntityId</Name>
            <DataField>EntityId</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>MessageDirection</Name>
            <DataField>MessageDirection</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>MessageId</Name>
            <DataField>MessageId</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>MessageStatus</Name>
            <DataField>MessageStatus</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>MessageType</Name>
            <DataField>MessageType</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>OutboundDataGenerated</Name>
            <DataField>OutboundDataGenerated</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>Message</Name>
            <DataField>RecId</DataField>
            <DataSource>sunIntMessage</DataSource>
        </AxDataEntityViewField>
        <!-- Fields from the message table (payload fields) -->
        <!-- <AxDataEntityViewField xmlns="" i:type="AxDataEntityViewMappedField">
            <Name>{FieldName}</Name>
            <DataField>{FieldName}</DataField>
            <DataSource>{Prefix}{IntCode}{EntityName}Message</DataSource>
        </AxDataEntityViewField> -->
    </Fields>
    <Keys>
        <AxDataEntityViewKey>
            <Name>EntityKey</Name>
            <Fields>
                <AxDataEntityViewKeyField><DataField>Message</DataField></AxDataEntityViewKeyField>
                <!-- Add additional natural key fields to make the key unique -->
            </Fields>
        </AxDataEntityViewKey>
    </Keys>
    <Mappings />
    <Ranges />
    <Relations />
    <StateMachines />
    <ViewMetadata>
        <SourceCode>
            <Methods />
        </SourceCode>
        <DataSources>
            <AxQuerySimpleRootDataSource>
                <Name>sunIntMessage</Name>
                <DynamicsAxisTable>sunIntMessage</DynamicsAxisTable>
                <DataSources>
                    <AxQuerySimpleEmbeddedDataSource>
                        <Name>{Prefix}{IntCode}{EntityName}Message</Name>
                        <DynamicsAxisTable>{Prefix}{IntCode}{EntityName}Message</DynamicsAxisTable>
                        <JoinMode>OuterJoin</JoinMode>
                        <Relations>Yes</Relations>
                    </AxQuerySimpleEmbeddedDataSource>
                </DataSources>
            </AxQuerySimpleRootDataSource>
        </DataSources>
    </ViewMetadata>
</AxDataEntityView>
```

---

### 3b — Inbound Entity View (External → D365)

Primary SIF data source: **`sunIntMessageEntity`** (the SIF DMF entity, not the raw table).

The structure is identical to the outbound view except:
1. Replace all `<DataSource>sunIntMessage</DataSource>` references with `<DataSource>sunIntMessageEntity</DataSource>`
2. Update `mapEntityToDataSource` to reference `sunIntMessageEntity`:

```xpp
    public void mapEntityToDataSource(DataEntityRuntimeContext _entityCtx,
        DataEntityDataSourceRuntimeContext _dataSourceCtx)
    {
        super(_entityCtx, _dataSourceCtx);

        switch (_dataSourceCtx.name())
        {
            case identifierStr(sunIntMessageEntity):
                sunIntMessageEntity intMessage = _dataSourceCtx.getBuffer();
                intMessage.EntityId = this.TableId;
                break;
        }
    }
```

3. Update `<ViewMetadata>` root data source to `sunIntMessageEntity`:

```xml
    <ViewMetadata>
        <SourceCode><Methods /></SourceCode>
        <DataSources>
            <AxQuerySimpleRootDataSource>
                <Name>sunIntMessageEntity</Name>
                <DynamicsAxisTable>sunIntMessageEntity</DynamicsAxisTable>
                <DataSources>
                    <AxQuerySimpleEmbeddedDataSource>
                        <Name>{Prefix}{IntCode}{EntityName}Message</Name>
                        <DynamicsAxisTable>{Prefix}{IntCode}{EntityName}Message</DynamicsAxisTable>
                        <JoinMode>OuterJoin</JoinMode>
                        <Relations>Yes</Relations>
                    </AxQuerySimpleEmbeddedDataSource>
                </DataSources>
            </AxQuerySimpleRootDataSource>
        </DataSources>
    </ViewMetadata>
```

> **Critical rule:** Using the wrong SIF message data source will break the framework's ability to
> route messages. Outbound → `sunIntMessage`. Inbound → `sunIntMessageEntity`. Do not mix them.
