# SIF File Type — Inbound Registration

## Step 5 — Register in `parseByDataType()` (Inbound)

Update the existing class extension to route the new enum value to your parse class.

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxClass\{Prefix}Class_sunIntGatewayParseService_Extension.xml`

Find the `parseByDataType()` method and add a new `case` block **before the closing `}`** of the switch:

```xpp
case (sunIntInterfaceDataType::{FileTypeName}):
    gGatewayParse    = new {Prefix}IntGatewayParse_{FileTypeName}(gGateWayQueue);
    parseClassFound  = true;
    break;
```

---

## Step 5b — Entity-specific parse class *(optional)*

If one entity using this file type needs extra post-parse logic (message splitting, header extraction, etc.), create a subclass:

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxClass\{Prefix}IntGatewayParse_{EntitySpecific}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}IntGatewayParse_{EntitySpecific}</Name>
  <SourceCode>
    <Declaration><![CDATA[
internal final class {Prefix}IntGatewayParse_{EntitySpecific} extends {Prefix}IntGatewayParse_{FileTypeName}
{
}
]]></Declaration>
    <Methods>
      <Method>
        <Name>run</Name>
        <Source><![CDATA[
    public void run()
    {
        super();
        this.postProcess();
    }
]]></Source>
      </Method>
      <Method>
        <Name>postProcess</Name>
        <Source><![CDATA[
    private void postProcess()
    {
        // Entity-specific post-parse logic (e.g., message splitting, header promotion)
    }
]]></Source>
      </Method>
    </Methods>
  </SourceCode>
</AxClass>
```

Then add an entity-specific case in `parseByEntity()` of `{Prefix}Class_sunIntGatewayParseService_Extension.xml`:

```xpp
case tableNum({Prefix}{IntCode}{EntityName}Entity):
    gGatewayParse   = new {Prefix}IntGatewayParse_{EntitySpecific}(gGateWayQueue);
    parseClassFound = true;
    break;
```

> `parseByEntity()` takes precedence over `parseByDataType()` in the base framework, so entity-specific routing wins when both match.
