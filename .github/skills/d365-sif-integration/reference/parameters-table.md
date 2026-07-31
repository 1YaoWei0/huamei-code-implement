# SIF Integration — Integration Parameters Table (Optional)

## Step 4b — (Optional) Integration Parameters Table

Some integrations require a dedicated parameters table to store integration-wide configuration
(e.g. API credentials, toggle flags, default values). ECOMM and ACCTG type integrations
typically use this pattern. WMS-type integrations may not need it.

**Create only if this integration requires its own configuration fields.**

**File:** `Metadata\{Model}\{Model}\AxTable\{Prefix}{IntCode}Parameters.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxTable xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}Parameters</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}{IntCode}Parameters</c> {IntCode} integration parameters table.
/// </summary>
public class {Prefix}{IntCode}Parameters extends common
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>find</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the single parameters record for this integration.
    /// </summary>
    /// <param name = "_update">Select for update</param>
    /// <returns>{Prefix}{IntCode}Parameters</returns>
    public static {Prefix}{IntCode}Parameters find(boolean _update = false)
    {
        {Prefix}{IntCode}Parameters parameters;

        if (_update)
        {
            parameters.selectForUpdate(true);
        }

        select parameters;

        return parameters;
    }
]]></Source>
            </Method>
        </Methods>
    </SourceCode>
    <Label>@{Model}:{LabelKeyForParameters}</Label>
    <SubscriberAccessLevel>
        <Read>Allow</Read>
    </SubscriberAccessLevel>
    <TableType>Parameter</TableType>
    <DeleteActions />
    <FieldGroups>
        <AxTableFieldGroup><Name>AutoReport</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoLookup</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup>
            <Name>AutoIdentification</Name>
            <AutoPopulate>Yes</AutoPopulate>
            <Fields />
        </AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoSummary</Name><Fields /></AxTableFieldGroup>
        <AxTableFieldGroup><Name>AutoBrowse</Name><Fields /></AxTableFieldGroup>
    </FieldGroups>
    <Fields>
        <!-- Add integration-specific configuration fields here -->
    </Fields>
    <FullTextIndexes />
    <Indexes />
    <Mappings />
    <Relations />
    <StateMachines />
</AxTable>
```

> **Rules:**
> - `TableType` must be `Parameter` — this marks the table as a singleton parameters table.
> - The `find()` method must be `static`, take an optional `_update` boolean, and do a plain
>   `select parameters` with no `where` clause (there is only ever one record).
> - Add a display menu item and security privilege to allow administrators to view and edit the
>   parameters record via a form.
