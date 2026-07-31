# SIF Integration — Number Sequence Module and Parameters Form Update

## Step 3 — Number Sequence Module Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}SeqModule.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}SeqModule</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}SeqModule</c> New {IntCode} number seq module class.
/// </summary>
public class {Prefix}Int{IntCode}SeqModule extends NumberSeqApplicationModule
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>loadModule</Name>
                <Source><![CDATA[
    /// <summary>
    /// {IntTicket}
    /// {Author} - {Date}
    /// loadModule method.
    /// </summary>
    public void loadModule()
    {
        NumberSeqDatatype datatype = NumberSeqDatatype::construct();

        datatype.parmDatatypeId(extendedtypenum({Prefix}{IntCode}OutboundMessageId));
        datatype.parmReferenceHelp(literalstr("{SeqRefLabel}"));
        datatype.parmReferenceLabel(literalstr("{SeqRefTitle}"));
        datatype.parmWizardIsContinuous(false);
        datatype.parmWizardIsManual(NoYes::No);
        datatype.parmWizardIsChangeDownAllowed(NoYes::Yes);
        datatype.parmWizardIsChangeUpAllowed(NoYes::Yes);
        datatype.parmWizardHighest(999999999);

        this.create(datatype);
    }

]]></Source>
            </Method>
            <Method>
                <Name>numberSeqModule</Name>
                <Source><![CDATA[
    /// <summary>
    /// {IntTicket}
    /// {Author} - {Date}
    /// numberSeqModule method.
    /// </summary>
    /// <returns>NumberSeqModule</returns>
    public NumberSeqModule numberSeqModule()
    {
        // OPTION A (default) — share the SIF framework number sequence module group:
        return NumberSeqModule::sunIntIntegrationFramework;

        // OPTION B — use a dedicated module (e.g. ACCTG (third-party accounting tool) pattern):
        // return NumberSeqModule::{Prefix}Int{IntCode};
        // If using Option B, you MUST also add a value to NumberSeqModule.{Prefix}.xml (see note below).
    }

]]></Source>
            </Method>
            <Method>
                <Name>buildModulesMapSubsciber</Name>
                <Source><![CDATA[
    /// <summary>
    /// {IntTicket}
    /// {Author} - {Date}
    /// buildModulesMapSubsciber Delegate method.
    /// </summary>
    /// <param name = "numberSeqModuleNamesMap">NumberSeq module names map</param>
    [SubscribesTo(classstr(NumberSeqGlobal),delegatestr(NumberSeqGlobal,buildModulesMapDelegate))]
    static void buildModulesMapSubsciber(Map numberSeqModuleNamesMap)
    {
        NumberSeqGlobal::addModuleToMap(classnum({Prefix}Int{IntCode}SeqModule), numberSeqModuleNamesMap);
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Agent instruction:** Before writing this class, confirm that the labels referenced by
> `{SeqRefLabel}` and `{SeqRefTitle}` exist in the model's label file. Substitute these tokens
> with their resolved `@{Model}:LabelKey` values (e.g. `@sunThreePL:OutboundMsgIdHelpText`) before
> writing the XML — `literalstr()` validates the label at compile time and will fail if the label
> is missing or the token is left unresolved.

---

> **`numberSeqModule()` — two options:**
> - **Option A (default):** Return `NumberSeqModule::sunIntIntegrationFramework`. Used by WMS and ECOMM type integrations.
>   Shares the SIF framework's number sequence group. No additional enum extension required.
> - **Option B (dedicated module):** Return `NumberSeqModule::{Prefix}Int{IntCode}`. Used by ACCTG type integrations.
>   Gives the integration its own isolated number sequence group. Requires adding a new value to the
>   existing `NumberSeqModule.{Prefix}.xml` enum extension file:
>   ```xml
>   <AxEnumValue>
>       <Name>{Prefix}Int{IntCode}</Name>
>       <Label>@{Model}:{LabelKeyForModule}</Label>
>   </AxEnumValue>
>   ```
>   Choose Option B when the integration must own its number sequences independently of other integrations.

---

## Step 4 — Update `{Prefix}Form_sunIntParameters_Extension` (SeqModule Load)

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Form_sunIntParameters_Extension.xml`

This file already exists. In the `init` method, add a `new {Prefix}Int{IntCode}SeqModule().load();`
call **before** `next init();`:

```xpp
    public void init()
    {
        new sun3PLNumberSeqModuleSunInt().load();
        // ... existing loads ...
        new {Prefix}Int{IntCode}SeqModule().load();    // ← ADD THIS LINE
        next init();
    }
```

> **Rule:** This call must appear before `next init()`. Order among the `load()` calls does not matter.
