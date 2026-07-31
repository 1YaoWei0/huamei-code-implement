# SIF File Type — Outbound Registration

## Step 8 — Register in `parseByDataType()` or `parseByEntity()` (Outbound)

Update the outbound queue processor extension to route the new file type.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxClass\{Prefix}Class_sunIntOutboundQueueProcessor_Extension.xml`

### Option A — Generic file-type routing (file format works for any entity)

Use this when the file format is generic and the same processor handles all entities that use this
file type. The abstract base class from Step 6 contains all the logic. Add to the
`parseByDataType()` switch:

```xpp
case (sunIntInterfaceDataType::{FileTypeName}):
    parseTypeFound = true;
    {Prefix}SunIntGatewayParseOutbound_{FileTypeName} processor =
        new {Prefix}SunIntGatewayParseOutbound_{FileTypeName}(gInterfaceMapping, gEntitySetup);
    processor.run();
    break;
```

### Option B — Entity-specific routing (one concrete processor per entity)

Use this when a specific entity requires its own file-generation logic that differs from other
entities using the same file type (concrete class created in Step 7). Add to the `parseByEntity()`
switch instead:

```xpp
case (tableNum({Prefix}{IntCode}{EntityName}Entity)):
    parseTypeFound = true;
    {Prefix}IntGatewayParseOutbound_{IntCode}{EntityName} processor =
        new {Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}(gInterfaceMapping, gEntitySetup);
    processor.run();
    break;
```

> **Option A** routes by file type — one processor handles every entity that uses `{FileTypeName}`.
> **Option B** routes by entity — each entity gets its own concrete processor class.
> Both options can coexist: use Option A as the default and Option B to override for specific entities
> (since `parseByEntity()` takes precedence over `parseByDataType()`).
