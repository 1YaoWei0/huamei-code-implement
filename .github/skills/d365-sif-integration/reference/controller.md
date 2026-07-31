# SIF Integration — Controller Class

## Step 11 — Controller Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageProcessingController.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingController</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessingController</c> {IntCode} message processing controller.
/// </summary>
[SysOperationJournaledParametersAttribute(true)]
public class {Prefix}Int{IntCode}MessageProcessingController extends SysOperationServiceController
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>new</Name>
                <Source><![CDATA[
    void new(IdentifierName            _className     = classStr({Prefix}Int{IntCode}MessageProcessing),
             IdentifierName            _methodName    = methodStr({Prefix}Int{IntCode}MessageProcessing, execute{IntCode}),
             SysOperationExecutionMode _executionMode = SysOperationExecutionMode::Synchronous)
    {
        super(_className, _methodName, _executionMode);
    }
]]></Source>
            </Method>
            <Method>
                <Name>construct</Name>
                <Source><![CDATA[
    /// <summary>
    /// Constructs the controller with a given execution mode.
    /// </summary>
    public static {Prefix}Int{IntCode}MessageProcessingController construct(
        SysOperationExecutionMode _mode = SysOperationExecutionMode::Synchronous)
    {
        {Prefix}Int{IntCode}MessageProcessingController lController =
            new {Prefix}Int{IntCode}MessageProcessingController();
        lController.parmExecutionMode(_mode);
        return lController;
    }
]]></Source>
            </Method>
            <Method>
                <Name>main</Name>
                <Source><![CDATA[
    /// <summary>
    /// Entry point for menu item action.
    /// </summary>
    public static void main(Args _args)
    {
        {Prefix}Int{IntCode}MessageProcessingController lController =
            {Prefix}Int{IntCode}MessageProcessingController::construct();
        lController.parmArgs(_args);
        lController.startOperation();
    }

]]></Source>
            </Method>
            <Method>
                <Name>defaultCaption</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns the dialog caption shown in the batch job description.
    /// </summary>
    protected ClassDescription defaultCaption()
    {
        return "{ProcessingCaption}";
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rule:** `[SysOperationJournaledParametersAttribute(true)]` ensures dialog parameters are
> journaled so they can be recovered after a batch recurrence.
