---
name: whs-processguide-extension
description: Reusable D365FO pattern for extending WHS Mobile (Warehouse app) ProcessGuide flows (controllers, steps, page builders, navigation agents, pass keys, validation, and execution wiring).
---

# D365FO WHS ProcessGuide Extension
## When to use
Use this skill when you need to extend or build a WHS mobile device menu item flow that runs on **ProcessGuide** in D365 Supply Chain / Warehouse Management.

Common goals:
- Add new **scan/validate** prompts (Item, Qty, LP, Location, WorkId, etc.)
- Insert steps before/after an existing step (e.g., before confirmation)
- Show additional context on confirmation pages
- Execute pick/put/posting logic in a controlled step (often without prompt)
- Keep the flow reliable and user-friendly with clear errors

## Inputs (fill these in before coding)
- **Menu item name** (WHSRFMenuItemTable.MenuItemName)
- **Entry mode(s)** (e.g., WorkZone vs WorkId vs LP)
- **Business object** being processed (WorkId/LineNum, ShipmentId, LicensePlateId, etc.)
- **Validation rules** for each scan (exact match, allow partial qty, allowed alternates, etc.)
- **Execution rules** (what step actually performs the work; partial vs full; LP-driven constraints)
- **Pass keys** you will store in session state (and their types)
- **Back/Cancel/Reset** expectations

## Core object types (what to create)

### 1) Controller (`ProcessGuideController`)
**Role:** Entry point. Owns session state and decides the initial step.

Typical overrides:
- `initialStepName()`
- `stepFactory()` (optional detours/navigation routes)
- `navigationAgentFactory()`

### 2) Step (`ProcessGuideStep` / `ProcessGuideStepWithoutPrompt`)
**Role:** One unit of the flow.

Use:
- `ProcessGuideStep` for prompt/confirm UI
- `ProcessGuideStepWithoutPrompt` for execution/posting/picking without UI

Common methods:
- `pageBuilderName()`
- `validateControls()` (preferred for prompt input validation)
- `isComplete()` (sometimes used for “complete when pass has value” steps)
- `doExecute()` (for without-prompt steps)

### 3) PageBuilder (`ProcessGuidePageBuilder`)
**Role:** Builds page UI controls.

Main methods:
- `addDataControls(ProcessGuidePage _page)`
- `addActionControls(ProcessGuidePage _page)`

Helpful API:
- `_page.addLabel(name, label, edt)`
- `_page.addTextBox(name, label, edt, enabled, defaultValue)`
- `_page.addButton(step.createAction(actionName), isDefault, optionalLabel)`

### 4) Navigation Agent (`ProcessGuideNavigationAgent`)
**Role:** Decide “next step name”.

Key method:
- `calculateNextStepName()` → `return classStr(NextStep);`

Important gotcha:
- `ProcessGuideNavigationAgent` does **not** provide a `controller` member.
  - If the navigation decision needs session/pass state, implement a constructor:

```x++
private ProcessGuideController controller;

public void new(ProcessGuideController _controller)
{
    controller = _controller;
}
```

…and ensure your factory constructs it using `new MyNavAgent(_controller)`.

### 5) Navigation Agent Factory (`ProcessGuideNavigationAgentAbstractFactory`)
**Role:** Given the current step, return the correct navigation agent.

Pattern:
- `createNavigationAgent(parameters)`
- `initializeNavigationAgent(stepName, controller)` with a `switch(stepName)`

### 6) Pass keys (`WhsrfPassthrough`)
**Role:** Cross-step session state.

Best practice:
- Define custom keys in a static `*DataTypeNames` class to avoid collisions.

Use:
- `pass.insert(key, value)`
- `pass.lookupStr(key)` / `pass.lookupReal(key)`
- `pass.exists(key)`
- `pass.remove(key)`

## Target architecture (recommended)
A safe, extensible pattern is:

1) **Entry step(s)**: capture Work context (zone/work id/license plate/etc.)
2) **Prompt/Validate step(s)**: scan/validate one concept per step (Item, Qty, Location…)
3) **Confirm step**: show what will happen using the scanned values
4) **Execute step (without prompt)**: perform the operation
5) **Loop/Complete**: decide next line/next work or show completion prompt

## Step-by-step implementation recipe

### 1) Identify the insertion point
Find where navigation currently routes to the step you want to augment.
- Often: where flow routes to a confirmation step

### 2) Create new prompt steps + page builders
For each scan/confirm prompt:
- `MyScanXStep` extends `ProcessGuideStep`
- `MyScanXPageBuilder` extends `ProcessGuidePageBuilder`

Validation approach:
- Put step-specific validation in `validateControls()`
- Read input from `processingResult.fieldValues`
- Throw `error("...")` for invalid input
- Store validated values into pass (custom keys)

### 3) Wire navigation
- Add navigation agents to chain your new steps:
  - `ScanItem → ScanQty → ExistingConfirm`
- Update the NavigationAgentFactory switch to return the correct agent for each step.

### 4) Reset/clear stale pass values
Whenever starting a new line/work:
- Remove prior confirmed/scanned values from pass so users must re-scan.

### 5) Update confirmation UI
If the confirmation page should show scanned values:
- Update the confirmation PageBuilder to display pass values
- Provide sensible fallback (e.g., show expected values if scanned values are absent)

### 6) Update execution logic (if needed)
If you confirmed a value (Qty, Item, LP) that must affect execution:
- Execution step should read pass values and use them

Partial qty rule of thumb:
- Only allow partial qty if the downstream execution API supports it.
- If not supported (common in some LP-driven flows), enforce full qty at validation time.

### 7) Add new objects to the VS project (`.rnrproj`)
Ensure new AxClasses are included so they appear in Solution Explorer.

### 8) Manual test checklist
- Happy path for each entry mode
- Negative scans (wrong item/qty/location)
- Looping behavior (next line / partial completion)
- Cancel/Reset/Back behavior

## Common gotchas
- **Nav agent needs controller**: add constructor + pass controller from factory.
- **Metadata not found** errors: the runtime environment must have your new AxClass XMLs under the model in PackagesLocalDirectory (ensure you’ve built/synced/deployed your model to the dev VM).
- **Key collisions**: avoid reusing standard keys for custom confirmations; prefer custom keys.
- **Partial qty**: don’t implement unless the execution API supports specifying qty.

## Definition of done checklist
- [ ] New steps/page builders compile and render
- [ ] Validation blocks incorrect scans with clear errors
- [ ] Pass keys are stored/cleared correctly per line/work
- [ ] Navigation routes through the new steps in all relevant paths
- [ ] Confirmation shows the correct values
- [ ] Execution uses confirmed values (when required)
- [ ] Objects added to `.rnrproj`
- [ ] Manual test completed (happy + negative + loop)
