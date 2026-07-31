# SIF File Type — Optional Extensions

## Step 9 — Table Extension: Interface Mappings *(optional)*

If the file type requires integration-level configuration (e.g., a filename prefix, subscription ID, delete flag), extend `sunIntInterfaceMappings`.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxTableExtension\sunIntInterfaceMappings.pac.xml`

Add new fields inside the `<Fields>` block:

```xml
<AxTableField i:type="AxTableFieldString">
  <Name>{Prefix}FileNamePrefix</Name>
  <ExtendedDataType>Description</ExtendedDataType>
  <IgnoreEDTRelation>Yes</IgnoreEDTRelation>
  <Label>File name prefix</Label>
</AxTableField>
```

> Check the existing `sunIntInterfaceMappings.pac.xml` before adding new fields — the file may already exist with fields added by earlier integrations. Add to, do not replace.

---

## Step 10 — Configuration Table, Security, and Menu Item *(optional)*

Some file types require admin-configurable lookup tables (e.g., a fixed-width file type might use a configuration table to define which record types/codes should generate separate SIF messages).

If your file type needs a configuration table:

### 10a — Configuration table

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxTable\{Prefix}{IntCode}{FileTypeName}Config.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTable xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}{IntCode}{FileTypeName}Config</Name>
  <Label>@sunThreePL:{Prefix}{IntCode}{FileTypeName}Config</Label>
  <SubscriberAccessLevel><Read>Allow</Read></SubscriberAccessLevel>
  <TitleField1><!-- key field name --></TitleField1>
  <AllowRowVersionChangeTracking>Yes</AllowRowVersionChangeTracking>
  <DeleteActions />
  <FieldGroups>
    <AxTableFieldGroup><Name>AutoReport</Name><Fields /></AxTableFieldGroup>
    <AxTableFieldGroup><Name>AutoLookup</Name><Fields /></AxTableFieldGroup>
    <AxTableFieldGroup><Name>AutoIdentification</Name><AutoPopulate>Yes</AutoPopulate><Fields /></AxTableFieldGroup>
    <AxTableFieldGroup><Name>AutoSummary</Name><Fields /></AxTableFieldGroup>
    <AxTableFieldGroup><Name>AutoBrowse</Name><Fields /></AxTableFieldGroup>
  </FieldGroups>
  <Fields>
    <!-- Add your configuration fields here -->
  </Fields>
  <FullTextIndexes />
  <Indexes>
    <AxTableIndex>
      <Name>KeyIdx</Name>
      <Fields>
        <AxTableIndexField><DataField><!-- key field --></DataField></AxTableIndexField>
      </Fields>
    </AxTableIndex>
  </Indexes>
  <Mappings />
  <Relations />
  <StateMachines />
</AxTable>
```

### 10b — Security privileges (Maintain + View)

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxSecurityPrivilege\{Prefix}{IntCode}{FileTypeName}ConfigMaintain.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}{IntCode}{FileTypeName}ConfigMaintain</Name>
  <Label>@sunThreePL:{Prefix}{IntCode}{FileTypeName}ConfigMaintain</Label>
  <DataEntityPermissions />
  <DirectAccessPermissions />
  <EntryPoints>
    <AxSecurityEntryPointReference>
      <Name>{Prefix}{IntCode}{FileTypeName}Config</Name>
      <Grant>
        <Correct>Allow</Correct>
        <Create>Allow</Create>
        <Delete>Allow</Delete>
        <Read>Allow</Read>
        <Update>Allow</Update>
      </Grant>
      <ObjectName>{Prefix}{IntCode}{FileTypeName}Config</ObjectName>
      <ObjectType>MenuItemDisplay</ObjectType>
    </AxSecurityEntryPointReference>
  </EntryPoints>
  <FormControlOverrides />
</AxSecurityPrivilege>
```

Create a corresponding **View** privilege with `<Read>Allow</Read>` only.

### 10c — Display menu item

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxMenuItemDisplay\{Prefix}{IntCode}{FileTypeName}Config.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemDisplay xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}{IntCode}{FileTypeName}Config</Name>
  <Label>@sunThreePL:{Prefix}{IntCode}{FileTypeName}Config</Label>
  <Object>{Prefix}{IntCode}{FileTypeName}Config</Object>
  <ObjectType>Form</ObjectType>
</AxMenuItemDisplay>
```
