# SIF Integration — Message Form Class

## Step 12 — Message Form Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageForm.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageForm</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageForm</c> {IntCode} integration message form class.
/// </summary>
public class {Prefix}Int{IntCode}MessageForm extends sunIntMessageForm
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>initIntegrationType</Name>
                <Source><![CDATA[
    /// <summary>
    /// Sets the integration type used to filter messages shown in the workspace form.
    /// </summary>
    protected void initIntegrationType()
    {
        integrationType = sunIntIntegrationType::{EnumValue};
    }
]]></Source>
            </Method>
            <Method>
                <Name>initFormDataSources</Name>
                <Source><![CDATA[
    /// <summary>
    /// Maps each entity name to its message detail data source shown in the workspace form.
    /// Add a case here for each per-entity message table as they are created.
    /// </summary>
    [HookableAttribute(true)]
    protected void initFormDataSources()
    {
        switch (entityName)
        {
            // Add cases here as per-entity objects are created, e.g.:
            // case tableStr({Prefix}{IntCode}SomeEntity):
            //     companyMessageDataSourceName = this.addMessageDataSource(
            //         tableStr({Prefix}{IntCode}SomeMessage), DataSourceLinkTypePropertyValues::Delayed);
            //     break;
        }
    }

]]></Source>
            </Method>
            <Method>
                <Name>sunIntMessageFormConstructor_constructIntMessageFormDelegate</Name>
                <Source><![CDATA[
    /// <summary>
    /// Subscribes to the SIF delegate that constructs integration-type-specific message form objects.
    /// </summary>
    [SubscribesTo(classStr(sunIntMessageFormConstructor),
        delegateStr(sunIntMessageFormConstructor, constructIntMessageFormDelegate))]
    public static void sunIntMessageFormConstructor_constructIntMessageFormDelegate(
        sunIntIntegrationType _integrationType,
        str _entityName,
        FormRun _formRun,
        EventHandlerResult _intMessageFormConstructResult)
    {
        if (_integrationType == sunIntIntegrationType::{EnumValue})
        {
            {Prefix}Int{IntCode}MessageForm messageForm = new {Prefix}Int{IntCode}MessageForm(_entityName, _formRun);
            _intMessageFormConstructResult.result(messageForm);
        }
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rule:** The delegate subscription method is how the SIF workspace form discovers which
> message form class to use. If this method is missing, the workspace will not display message
> details for this integration type.
