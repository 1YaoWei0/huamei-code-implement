# SIF Integration — Batch Task Class

## Step 10 — Batch Task Class

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageProcessingBatchTask.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxClass xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingBatchTask</Name>
    <SourceCode>
        <Declaration><![CDATA[
/// <summary>
/// {IntTicket}
/// {Author} - {Date}
/// <c>{Prefix}Int{IntCode}MessageProcessingBatchTask</c> {IntCode} message processing batch task.
/// </summary>
public class {Prefix}Int{IntCode}MessageProcessingBatchTask extends sunIntMessageProcessingBatchTask
{
}
]]></Declaration>
        <Methods>
            <Method>
                <Name>executeProcessingBatchTask</Name>
                <Source><![CDATA[
    /// <summary>
    /// Picks up waiting tasks for the given process/direction/level and processes them.
    /// Uses pessimistic locking and readPast to handle concurrent batch threads safely.
    /// </summary>
    /// <param name = "_contract">Processing batch task contract</param>
    protected void executeProcessingBatchTask(sunIntMessageProcessingBatchTaskContract _contract)
    {
        super(_contract);

        {Prefix}Int{IntCode}MessageProcessingTask lMessageProcessingTask;
        lMessageProcessingTask.readPast(true);

        do
        {
            try
            {
                ttsbegin;

                select firstonly pessimisticlock lMessageProcessingTask
                    where lMessageProcessingTask.ProcessId        == intMessageProcessingTaskContract.parmProcessId()
                       && lMessageProcessingTask.MessageDirection == intMessageProcessingTaskContract.parmMessageDirection()
                       && lMessageProcessingTask.ExecutionLevel   == intMessageProcessingTaskContract.parmExecutionLevel()
                       && lMessageProcessingTask.ProcessStatus    == BatchStatus::Waiting;

                if (lMessageProcessingTask)
                {
                    lMessageProcessingTask.ProcessStatus = BatchStatus::Executing;
                    lMessageProcessingTask.doUpdate();
                }

                ttscommit;

                if (lMessageProcessingTask)
                {
                    sunIntMessageProcessingKeyProcessor::construct(
                        lMessageProcessingTask.ProcessId,
                        lMessageProcessingTask.EntityId,
                        lMessageProcessingTask.ProcessingKey,
                        lMessageProcessingTask.MessageDirection).processKey();

                    ttsbegin;
                    lMessageProcessingTask.reread();
                    lMessageProcessingTask.ProcessStatus = BatchStatus::Finished;
                    lMessageProcessingTask.doUpdate();
                    ttscommit;
                }
            }
            catch
            {
                error(strFmt("@{Model}:{MsgProcessingFailedLabel}",
                    strFmt(con2Str(lMessageProcessingTask.ProcessingKey, ', '))));

                ttsbegin;
                lMessageProcessingTask.reread();
                lMessageProcessingTask.ProcessStatus = BatchStatus::Error;
                lMessageProcessingTask.doUpdate();
                ttscommit;
            }
        }
        while (lMessageProcessingTask);
    }

]]></Source>
            </Method>
        </Methods>
    </SourceCode>
</AxClass>
```

> **Rule:** `doUpdate()` is used intentionally here (not `update()`) because the status update
> must bypass business logic events on the task table. This is the established framework pattern
> for processing task status management.
