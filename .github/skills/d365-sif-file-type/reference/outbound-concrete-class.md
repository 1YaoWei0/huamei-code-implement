# SIF File Type — Concrete Outbound Processor

## Step 7 — Concrete Outbound Processor *(optional)*

If the abstract class in Step 6 covers all logic, skip this step. Otherwise create one concrete subclass per entity that needs entity-specific outbound generation:

**File:** `Metadata\SunriseIntegrationFramework3PL\Sunrise Integration Framework - 3PL\AxClass\{Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
  <Name>{Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}</Name>
  <SourceCode>
    <Declaration><![CDATA[
/// <summary>
/// Outbound {FileTypeName} file generator for {EntityName}
/// </summary>
public class {Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}
    extends {Prefix}SunIntGatewayParseOutbound_{FileTypeName}
{
}
]]></Declaration>
    <Methods>
      <Method>
        <Name>generateFileName</Name>
        <Source><![CDATA[
    public void generateFileName()
    {
        // Provide entity-specific file naming if needed, otherwise super() is sufficient.
        super();
    }
]]></Source>
      </Method>
    </Methods>
  </SourceCode>
</AxClass>
```
