# SIF File Type — Setup Parameters

Use this reference to identify all tokens and determine which objects need to be created before writing any code.

---

## Parameters

| Token | Meaning | FW example |
|-------|---------|-------------|
| `{FileTypeName}` | Short name for the file type (PascalCase) | `FW` |
| `{Prefix}` | Model prefix | `sun` |
| `{IntCode}` | Integration code (for entity-specific objects) | `3PL` |
| `{Model}` | Target model folder name | `SunriseIntegrationFramework3PL` |

---

## Path Note

All reference files in this skill show example paths using the 3PL integration:
```
Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\...
```

**Before creating any files, verify the actual folder structure for your model.** The outer folder
name and inner subfolder name do not always match. Use your file system or the existing `.rnrproj`
project file to confirm the correct path pattern for the integration you are extending.

---

## Object Checklist

### Always required (both directions)

- [ ] Step 1 — Enum value in `sunIntInterfaceDataType.pac.xml`

### Inbound only

- [ ] Step 2 — EDTs for custom field layout descriptors *(optional, only if field-level config is needed)*
- [ ] Step 3 — Table extension on `sunIntGatewayParseSequenceFields.pac.xml` *(optional, only with custom EDTs)*
- [ ] Step 4 — Inbound parse class extending `sunIntGatewayParse_FlatFile` (or existing sub-class)
- [ ] Step 5 — Register in `{Prefix}Class_sunIntGatewayParseService_Extension.parseByDataType()`
- [ ] Step 5b *(optional)* — Entity-specific parse class + `parseByEntity()` case

### Outbound only

- [ ] Step 6 — Abstract outbound processor class extending `{Prefix}SunIntGatewayParseOutbound`
- [ ] Step 7 — Concrete outbound processor class *(optional — implement directly in step 6 if only one entity)*
- [ ] Step 8 — Register in `{Prefix}Class_sunIntOutboundQueueProcessor_Extension.parseByDataType()`

### Optional — extended configuration

- [ ] Step 9 — Table extension on `sunIntInterfaceMappings.pac.xml` *(file-type-specific config fields)*
- [ ] Step 10 — Configuration/grouping table + security privileges + menu item
