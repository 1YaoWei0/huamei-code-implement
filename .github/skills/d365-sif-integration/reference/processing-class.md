# SIF Integration — Message Processing Class

## Step 9 — Message Processing Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageProcessing.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessing</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessing</c> {IntCode} message processing class.
/// </summary>
public class {Prefix}Int{IntCode}MessageProcessing extends sunIntMessageProcessing
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>execute{IntCode}</Name>
                <Source><![CDATA[
    /// <summary>
    /// Entry point called by the controller. Delegates to the base execute() method.
    /// </summary>
    /// <param name = "_contract">{Prefix}Int{IntCode}MessageProcessingContract</param>
    public void execute{IntCode}({Prefix}Int{IntCode}MessageProcessingContract _contract)
    {
        this.execute(_contract);
    }

]]></Source>
            </Method>
            <Method>
                <Name>createProcessingTask</Name>
                <Source><![CDATA[
    /// <summary>
    /// Creates a {Prefix}Int{IntCode}MessageProcessingTask record for a given entity and direction.
    /// </summary>
    protected void createProcessingTask(sunIntEntitySetup _intEntitySetup, sunIntMessageDirection _msgDirection,
                                        container _processingKeyVal, sunIntProcessingKeyIndexId _processingKeyIndexId)
    {
        {Prefix}Int{IntCode}MessageProcessingTask lMsgProcessingTask;

        ttsbegin;
        lMsgProcessingTask.ProcessId            = gProcessId;
        lMsgProcessingTask.ExecutionLevel       = _intEntitySetup.ExecutionLevel;
        lMsgProcessingTask.EntityId             = _intEntitySetup.EntityId;
        lMsgProcessingTask.MessageDirection     = _msgDirection;
        lMsgProcessingTask.ProcessingKey        = _processingKeyVal;
        lMsgProcessingTask.ProcessingKeyIndexId = _processingKeyIndexId;
        lMsgProcessingTask.ProcessStatus        = BatchStatus::Waiting;
        lMsgProcessingTask.insert();
        ttscommit;
    }
]]></Source>
            </Method>
            <Method>
                <Name>isLevelComplete</Name>
                <Source><![CDATA[
    /// <summary>
    /// Returns true when no waiting or executing tasks remain for the given direction/level.
    /// </summary>
    protected boolean isLevelComplete(sunIntMessageDirection _messageDirection, sunIntExecutionLevel _level)
    {
        {Prefix}Int{IntCode}MessageProcessingTask lMsgProcessingTask;

        select firstonly lMsgProcessingTask
            where lMsgProcessingTask.ProcessId        == gProcessId
               && lMsgProcessingTask.MessageDirection == _messageDirection
               && lMsgProcessingTask.ExecutionLevel   == _level
               && lMsgProcessingTask.ProcessStatus    <= BatchStatus::Executing;

        return (lMsgProcessingTask.RecId == 0);
    }

]]></Source>
            </Method>
            <Method>
                <Name>processMessages</Name>
                <Source><![CDATA[
    /// <summary>
    /// Processes all enabled entities for this integration type and direction.
    /// </summary>
    protected void processMessages(sunIntMessageDirection _processDirection)
    {
        {Prefix}Int{IntCode}MessageProcessingContract contract;
        sunIntEntitySetup intEntitySetup;
        Map batchTasksPerLevel = new Map(Types::Integer, Types::Integer);

        contract = intMessageProcessingContract as {Prefix}Int{IntCode}MessageProcessingContract;

        while select intEntitySetup
            order by ExecutionLevel
            where intEntitySetup.IntegrationType == contract.integrationType()
               && intEntitySetup.Enabled
               && ((intEntitySetup.EntitySyncMethod == sunIntEntitySyncMethod::BiDirectional) ||
                   (_processDirection == sunIntMessageDirection::Inbound  && intEntitySetup.EntitySyncMethod == sunIntEntitySyncMethod::ExternalToDynamics) ||
                   (_processDirection == sunIntMessageDirection::Outbound && intEntitySetup.EntitySyncMethod == sunIntEntitySyncMethod::DynamicsToExternal))
               && intEntitySetup.EntityName == contract.entityName()
        {
            sunIntEntity_Base intEntity_Base = intEntitySetup.makeIntEntityBaseObject();

            if ((!intEntity_Base.canProcessInbound()  && _processDirection == sunIntMessageDirection::Inbound) ||
                (!intEntity_Base.canProcessOutbound() && _processDirection == sunIntMessageDirection::Outbound))
            {
                error(strFmt("@sunInt:MsgProcessingNotSupported",
                    enum2Str(_processDirection), intEntitySetup.integrationType,
                    tableId2Name(intEntitySetup.EntityId)));
            }
            else
            {
                if (_processDirection == sunIntMessageDirection::Outbound
                    && intEntitySetup.OutboundProcessingMethod == sunIntOutboundProcessingMethod::RecurringDataJob)
                {
                    new sunIntMessageProcessingOutboundRecurringJob(intEntitySetup).execute();
                    continue;
                }

                if (_processDirection == sunIntMessageDirection::Outbound
                    && intEntitySetup.OutboundProcessingMethod == sunIntOutboundProcessingMethod::IntegrationGatewayQueue)
                {
                    // The CoC extension on sunIntOutboundQueueProcessor ({Prefix}Class_sunIntOutboundQueueProcessor_Extension)
                    // intercepts parseByDataType() / parseByEntity() and routes to the correct file-type
                    // or entity-specific processor — no subclass instantiation needed here.
                    new sunIntOutboundQueueProcessor(intEntitySetup).execute();
                    continue;
                }

                int batchTasksCreated = this.createOrProcessTasks(intEntitySetup, _processDirection);

                if (this.isExecutingInBatch() && batchTasksCreated)
                {
                    int currentLevelBatchTasks;
                    if (batchTasksPerLevel.exists(intEntitySetup.ExecutionLevel))
                    {
                        currentLevelBatchTasks = batchTasksPerLevel.lookup(intEntitySetup.ExecutionLevel);
                    }
                    batchTasksPerLevel.insert(intEntitySetup.ExecutionLevel, currentLevelBatchTasks + batchTasksCreated);
                }

                this.createAndExecuteBatchRuntimeTasks(_processDirection, batchTasksPerLevel);
            }
        }
    }

]]></Source>
            </Method>
            <Method>
                <Name>populateOutboundMessageData</Name>
                <Source><![CDATA[
    /// <summary>
    /// Calls createOutboundMessage() on each enabled outbound entity for this integration type.
    /// </summary>
    protected void populateOutboundMessageData()
    {
        {Prefix}Int{IntCode}MessageProcessingContract contract;
        sunIntEntitySetup lIntEntitySetup;

        contract = intMessageProcessingContract as {Prefix}Int{IntCode}MessageProcessingContract;

        while select lIntEntitySetup
            order by lIntEntitySetup.ExecutionLevel
            where lIntEntitySetup.Enabled
               && lIntEntitySetup.IntegrationType == contract.integrationType()
               && (lIntEntitySetup.EntitySyncMethod == sunIntEntitySyncMethod::BiDirectional
                || lIntEntitySetup.EntitySyncMethod == sunIntEntitySyncMethod::DynamicsToExternal)
               && lIntEntitySetup.EntityName == contract.entityName()
        {
            {Prefix}{IntCode}Entity_Base lEntity = lIntEntitySetup.makeIntEntityBaseObject() as {Prefix}{IntCode}Entity_Base;
            lEntity.createOutboundMessage();
        }
    }

]]></Source>
            </Method>
            <Method>
                <Name>createMessageProcessingRuntimeTask</Name>
                <Source><![CDATA[
    /// <summary>
    /// Creates a runtime batch task controller for multi-threaded message processing.
    /// </summary>
    protected SysOperationServiceController createMessageProcessingRuntimeTask(
        sunIntMessageDirection _messageDirection, sunIntExecutionLevel _level)
    {
        SysOperationServiceController processingTaskController = new SysOperationServiceController(
            classStr({Prefix}Int{IntCode}MessageProcessingBatchTask),
            methodStr({Prefix}Int{IntCode}MessageProcessingBatchTask, executeProcessingBatchTask));

        processingTaskController.parmDialogCaption(
            strFmt("{BatchTaskLevelLabel}", _messageDirection, _level));

        sunIntMessageProcessingBatchTaskContract processingTaskContract =
            processingTaskController.getDataContractObject(identifierStr(_contract));

        processingTaskContract.parmProcessId(gProcessId);
        processingTaskContract.parmMessageDirection(_messageDirection);
        processingTaskContract.parmExecutionLevel(_level);

        return processingTaskController;
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rule:** The public entry-point method is named `execute{IntCode}` (e.g., `execute3PL`).
> The controller's `new()` method references both this class name and this method name.
