# SIF Integration — UI Builder

## Step 8 — UI Builder

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageProcessingUIBuilder.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingUIBuilder</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessingUIBuilder</c> {IntCode} processing UI builder.
/// </summary>
public class {Prefix}Int{IntCode}MessageProcessingUIBuilder extends SysOperationAutomaticUIBuilder
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>postRun</Name>
                <Source><![CDATA[
    /// <summary>
    /// Registers a lookup override on the entityName dialog field after the dialog renders.
    /// </summary>
    public void postRun()
    {
        super();

        DialogField dialogFieldElement;

        dialogFieldElement = this.bindInfo().getDialogField(
            this.dataContractObject(),
            methodStr({Prefix}Int{IntCode}MessageProcessingContract, entityName));

        dialogFieldElement.registerOverrideMethod(
            methodStr(FormStringControl, lookup),
            methodStr({Prefix}Int{IntCode}MessageProcessingUIBuilder, entityLookup),
            this);
    }

]]></Source>
            </Method>
            <Method>
                <Name>entityLookup</Name>
                <Source><![CDATA[
    /// <summary>
    /// Shows a lookup of enabled sunIntEntitySetup records for this integration type.
    /// </summary>
    /// <param name = "_control">The dialog string control invoking the lookup</param>
    public void entityLookup(FormStringControl _control)
    {
        Query               query = new Query();
        QueryBuildDataSource qbds;
        QueryBuildRange     qbr;

        SysTableLookup sysTableLookup = SysTableLookup::newParameters(
            tableNum(sunIntEntitySetup), _control);
        sysTableLookup.addLookupfield(fieldNum(sunIntEntitySetup, EntityName));

        qbds = query.addDataSource(tableNum(sunIntEntitySetup));
        qbr  = qbds.addRange(fieldNum(sunIntEntitySetup, IntegrationType));
        qbr.value(SysQuery::value(sunIntIntegrationType::{EnumValue}));

        sysTableLookup.parmQuery(query);
        sysTableLookup.performFormLookup();
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```
