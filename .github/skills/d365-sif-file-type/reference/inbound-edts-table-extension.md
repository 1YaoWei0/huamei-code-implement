# SIF File Type — Inbound EDTs and Table Extension

## Step 2 — EDTs for Custom Field Descriptors *(Inbound — optional)*

Create one EDT per custom field descriptor your parse class needs. For fixed-width files, three are typical:
- `{Prefix}{FileTypeName}FieldLength` (Int) — how many characters the field occupies
- `{Prefix}{FileTypeName}FieldStartPosition` (Int) — zero-based start index in the row string
- `{Prefix}{FileTypeName}FilePadChar` (String, size 1) — pad character for outbound fixed-width writing

**File pattern:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxEdt\{Prefix}{FileTypeName}FieldLength.xml`

```xml
<AxEdt xmlns:i="http://www.w3.org/2001/XMLSchema-instance" i:type="AxEdtInt">
  <Name>{Prefix}{FileTypeName}FieldLength</Name>
  <Label>@sunThreePL:{FileTypeName}FieldLength</Label>
  <ArrayElements />
  <Relations />
  <TableReferences />
  <AllowNegative>No</AllowNegative>
</AxEdt>
```

For a String EDT, replace `i:type="AxEdtInt"` with `i:type="AxEdtString"` and add `<StringSize>N</StringSize>`.

---

## Step 3 — Table Extension: Parse Sequence Fields *(Inbound — optional)*

Add the custom descriptor EDTs as fields on `sunIntGatewayParseSequenceFields` so users can configure per-field layout in the SIF UI.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxTableExtension\sunIntGatewayParseSequenceFields.pac.xml`

```xml
<AxTableExtension xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>sunIntGatewayParseSequenceFields.pac</Name>
  <FieldGroupExtensions />
  <FieldGroups />
  <FieldModifications />
  <Fields>
    <AxTableField i:type="AxTableFieldInt">
      <Name>{Prefix}{FileTypeName}FieldLength</Name>
      <ExtendedDataType>{Prefix}{FileTypeName}FieldLength</ExtendedDataType>
      <IgnoreEDTRelation>Yes</IgnoreEDTRelation>
    </AxTableField>
    <AxTableField i:type="AxTableFieldInt">
      <Name>{Prefix}{FileTypeName}FieldStartPosition</Name>
      <ExtendedDataType>{Prefix}{FileTypeName}FieldStartPosition</ExtendedDataType>
      <IgnoreEDTRelation>Yes</IgnoreEDTRelation>
    </AxTableField>
    <AxTableField i:type="AxTableFieldString">
      <Name>{Prefix}{FileTypeName}FilePadChar</Name>
      <ExtendedDataType>{Prefix}{FileTypeName}FilePadChar</ExtendedDataType>
      <IgnoreEDTRelation>Yes</IgnoreEDTRelation>
    </AxTableField>
  </Fields>
  <FullTextIndexes />
  <Indexes />
  <Mappings />
  <PropertyModifications />
  <RelationExtensions />
  <RelationModifications />
  <Relations />
</AxTableExtension>
```

> Only add the fields you actually created in Step 2. If your file type uses a delimiter-based format, you may not need any custom EDTs and can skip Steps 2 and 3 entirely.
