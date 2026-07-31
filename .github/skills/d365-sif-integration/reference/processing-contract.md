# SIF Integration — Message Processing Contract

## Step 7 — Message Processing Contract

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageProcessingContract.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingContract</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessingContract</c> {IntCode} message processing contract.
/// </summary>
[DataContractAttribute,
    SysOperationContractProcessingAttribute(classStr({Prefix}Int{IntCode}MessageProcessingUIBuilder))]
public class {Prefix}Int{IntCode}MessageProcessingContract extends sunIntMessageProcessingContract implements SysOperationValidatable
{
    DMFEntityName   dmfEntityName;
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>integrationType</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the integration type for this contract.
    /// </summary>
    /// <returns>sunIntIntegrationType</returns>
    public sunIntIntegrationType integrationType()
    {
        return sunIntIntegrationType::{EnumValue};
    }
]]></Source>
            </Method>
            <Method>
                <Name>entityName</Name>
                <Source><![CDATA[
    /// <summary>
    /// Parm method for the entity name used to filter which entity is processed.
    /// </summary>
    /// <param name = "_dmfEntityName">Entity name</param>
    /// <returns>DMFEntityName</returns>
    [DataMemberAttribute,
        SysOperationDisplayOrderAttribute('2'),
        SysOperationLabelAttribute(literalStr("{EntityNameLabel}"))]
    public DMFEntityName entityName(DMFEntityName _dmfEntityName = dmfEntityName)
    {
        dmfEntityName = _dmfEntityName;
        return dmfEntityName;
    }
]]></Source>
            </Method>
            <Method>
                <Name>validate</Name>
                <Source><![CDATA[
    /// <summary>
    /// Validates that entityName is supplied and exists as an enabled entity setup record.
    /// </summary>
    /// <returns>boolean</returns>
    public boolean validate()
    {
        boolean ret = true;

        if (ret && !dmfEntityName)
        {
            ret = checkFailed("@{Model}:IntEntityNameIsNotSpecified");
        }

        if (ret && dmfEntityName)
        {
            sunIntEntitySetup intEntitySetup;

            select firstonly RecId from intEntitySetup
                where intEntitySetup.IntegrationType == sunIntIntegrationType::{EnumValue}
                    && intEntitySetup.Enabled
                    && intEntitySetup.EntityName == dmfEntityName;

            if (!intEntitySetup.RecId)
            {
                ret = checkFailed(strFmt("@{Model}:IntEntityNameValidateionFailed", dmfEntityName));
            }
        }

        return ret;
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rules:**
> - `[DataContractAttribute]` and `SysOperationContractProcessingAttribute` referencing the UIBuilder
>   are both required for the SysOperation framework to wire the dialog correctly.
> - The `validate()` method must check that the entity name maps to an enabled `sunIntEntitySetup`
>   record for this integration type.
> - Error labels should be created in the label file if they do not yet exist.
