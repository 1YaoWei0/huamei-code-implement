# X++ Workflow Development — Code Review Checklist

Use this checklist to validate workflow type customizations, document classes, submission managers,
and workflow event handlers in D365 F&O.

---

## Workflow Type Artifacts

A complete workflow type consists of:

| Artifact | Role |
|---|---|
| Workflow category | Binds the workflow type to a module |
| Query | Accesses the workflow document table (drives condition fields) |
| Workflow document class | Extends `WorkflowDocument`; binds the query; exposes fields for configuration conditions |
| Workflow type | AOT element binding document, category, event handlers, menu items |
| Event handler class | Handles started / completed / canceled / configuration-change events |
| Approval / task elements | Each with its own element-level event handlers |
| Submission manager class | `main(Args)` entry point behind the `SubmitToWorkflowMenuItem` action menu item |

### Rules to Enforce

- Use the **Workflow wizard** output as the baseline — hand-built types frequently miss the event handler or menu item bindings. Flag a workflow type whose `SubmitToWorkflowMenuItem` or `Document` property is unset.
- The document class query must include **every field used in workflow conditions** — flag conditions that reference fields missing from the query.
- Fields exposed for conditions should come from the document and its direct parents — flag deep joins in the workflow query (evaluated on every condition check).

---

## Submission Rules

- Override **`canSubmitToWorkflow()`** on the table to control when the Submit button is active (typically `ret = this.Status == <Draft>` plus `super()`); flag workflow-enabled tables that never gate submission.
- The submission manager `main()` must:
  - Activate via `Workflow::activateFromWorkflowType(workflowTypeStr(...), _recId, _note, NoYes::No)` — flag hardcoded workflow type name strings (use `workflowTypeStr()`).
  - Update the document status to *Submitted* inside `ttsBegin`/`ttsCommit`.
  - Wrap activation in `try/catch` and surface failures — flag empty catch blocks.
  - Refresh the caller (`_args.caller()`) so the workflow toolbar updates.

---

## Event Handler Rules

- Workflow-type-level handlers implement `WorkflowStartedEventHandler`, `WorkflowCompletedEventHandler`, `WorkflowCanceledEventHandler`; element-level handlers implement the corresponding `WorkflowElement*EventHandler` interfaces.
- **Document status transitions belong in event handlers**, not in UI code — completed → *Approved*, canceled → returned to *Draft*, etc. Flag status writes scattered outside the handler classes.
- Handlers run in the workflow runtime context, not an interactive session — flag dialogs, `Box::`, or user-context assumptions inside handlers.
- Handler updates to the document must select `forUpdate` inside a transaction — same table-write discipline as everywhere else (see `data-access.md`).

---

## Runtime Behavior to Review Against

- Workflow execution is **asynchronous**: submissions are queued and processed by the *Workflow message processing* batch job. Flag code that assumes the workflow state or document status changes immediately after `activateFromWorkflowType` returns.
- The runtime creates a **work item per assigned user** for manual tasks and per approval step assignee — logic that assumes a single work item per document is wrong for multi-assignee steps.
- A workflow configuration can change between submission and completion — handlers should read current document data, not assume submission-time values.

---

## Key Rules Summary

1. Document class query must contain every condition field.
2. Gate submission with `canSubmitToWorkflow()`; submit via `Workflow::activateFromWorkflowType` with `workflowTypeStr()`.
3. Status transitions live in workflow event handlers, wrapped in proper transactions.
4. Never assume synchronous processing — workflow runs from a batch queue.
5. No interactive UI in handler code paths.
