# SIF File Type — Enum Registration

## Step 1 — Register the File Type Enum Value

Add the new file type value to the `sunIntInterfaceDataType` enum extension.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxEnumExtension\sunIntInterfaceDataType.pac.xml`

```xml
<AxEnumExtension>
  <Name>sunIntInterfaceDataType.pac</Name>
  <EnumValues>
    <!-- existing values... -->
    <AxEnumValue>
      <Name>{FileTypeName}</Name>
      <Label>@sunThreePL:{FileTypeName}FileType</Label>
    </AxEnumValue>
  </EnumValues>
  <PropertyModifications />
  <ValueModifications />
</AxEnumExtension>
```

> Add the corresponding label entry to the SunriseIntegrationFramework3PL label file (`en-US.label.txt`).
