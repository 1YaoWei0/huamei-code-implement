# SIF Integration — Entity Setup Event Handler and Helper

## Step 13 — Entity Setup Event Handler

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}Table_sunIntEntitySetup_EventHandler.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}Table_sunIntEntitySetup_EventHandler</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}Table_sunIntEntitySetup_EventHandler</c> entity setup table event handler.
/// </summary>
internal final class {Prefix}Int{IntCode}Table_sunIntEntitySetup_EventHandler
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>sunIntEntitySetup_onValidatingField</Name>
                <Source><![CDATA[
    /// <summary>
    /// Validates the Enabled field when toggled on a sunIntEntitySetup record for this integration.
    /// </summary>
    [DataEventHandler(tableStr(sunIntEntitySetup), DataEventType::ValidatingField)]
    public static void sunIntEntitySetup_onValidatingField(Common sender, DataEventArgs e)
    {
        sunIntEntitySetup      intEntitySetup         = sender as sunIntEntitySetup;
        ValidateFieldEventArgs validateFieldEventArgs = e as ValidateFieldEventArgs;
        boolean ret = validateFieldEventArgs.parmValidateResult();

        switch (validateFieldEventArgs.parmFieldId())
        {
            case fieldnum(sunIntEntitySetup, Enabled):
                if (intEntitySetup.Enabled)
                {
                    ret = ret && {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper
                        ::construct(intEntitySetup).validate{IntCode}IntegrationDirection();
                }
                break;
        }

        validateFieldEventArgs.parmValidateResult(ret);
    }
]]></Source>
            </Method>
            <Method>
                <Name>sunIntEntitySetup_onValidatingWrite</Name>
                <Source><![CDATA[
    /// <summary>
    /// Validates integration direction on write for enabled entity setup records.
    /// </summary>
    [DataEventHandler(tableStr(sunIntEntitySetup), DataEventType::ValidatingWrite)]
    public static void sunIntEntitySetup_onValidatingWrite(Common sender, DataEventArgs e)
    {
        sunIntEntitySetup intEntitySetup = sender as sunIntEntitySetup;
        ValidateEventArgs ve             = e as ValidateEventArgs;
        boolean ret = ve.parmValidateResult();

        if (intEntitySetup.Enabled)
        {
            ret = ret && {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper
                ::construct(intEntitySetup).validate{IntCode}IntegrationDirection();
        }

        ve.parmValidateResult(ret);
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

---

## Step 14 — Entity Setup Helper

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper</c> entity setup helper.
/// </summary>
internal final class {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper
{
    sunIntEntitySetup gIntEntitySetup;
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>construct</Name>
                <Source><![CDATA[
    /// <summary>
    /// Constructs the helper for the given entity setup record.
    /// </summary>
    public static {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper construct(sunIntEntitySetup _intEntitySetup)
    {
        {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper helper =
            new {Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper();
        helper.gIntEntitySetup = _intEntitySetup;
        return helper;
    }

]]></Source>
            </Method>
            <Method>
                <Name>validate{IntCode}IntegrationDirection</Name>
                <Source><![CDATA[
    /// <summary>
    /// Validates that each entity's EntitySyncMethod is compatible with its expected direction.
    /// Add cases here for each per-entity class as they are created.
    /// Outbound-only entities must use DynamicsToExternal; inbound-only use ExternalToDynamics.
    /// </summary>
    /// <returns>boolean — false and checkFailed() if direction is wrong</returns>
    public boolean validate{IntCode}IntegrationDirection()
    {
        boolean ret = true;

        switch (gIntEntitySetup.EntityId)
        {
            // Add cases here as per-entity objects are created, e.g.:
            // case tableNum({Prefix}{IntCode}SomeEntity):
            //     if (gIntEntitySetup.EntitySyncMethod != sunIntEntitySyncMethod::DynamicsToExternal)
            //     {
            //         ret = checkFailed("@sunInt:SyncMethodMustBeD365ToExt");
            //     }
            //     break;
        }

        return ret;
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```
