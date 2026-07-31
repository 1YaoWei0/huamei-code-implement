# X++ Inventory & Warehouse Patterns — Code Review Checklist

Use this checklist for code that touches inventory dimensions (`InventDim`) or WHS mobile device
(ProcessGuide) flows. For full WHS ProcessGuide implementation recipes, use the
`whs-processguide-extension` skill if it is available in the repository — this file covers the
review rules.

---

## InventDim (Inventory Dimensions)

`InventDim` records are **shared, immutable combinations** — one record represents a dimension
combination referenced by any number of transactions.

### Rules to Enforce

- **Never `insert()` an `InventDim` buffer directly** — always resolve through `InventDim::findOrCreate(inventDim)`. Flag direct inserts.
- **Never update an existing `InventDim` record** — other transactions share it. To change a dimension on a transaction: copy the buffer, modify the field, `findOrCreate()` the new combination, and assign the resulting `InventDimId`. Flag any `update()`/`forUpdate` on InventDim.
- `inventDim.clear()` before building a combination from scratch — a reused buffer silently carries dimensions from the previous use. Flag buffer reuse without `clear()`.
- Use `InventDim::findOrCreateBlank()` for the empty combination — flag hand-built blank combinations.
- Treat `InventDimId` values as opaque and immutable — flag code that persists an `InventDimId` and later expects the underlying record to have changed.
- Compare combinations by relevant fields (respecting the item's dimension group), not by `InventDimId` equality — two logically equivalent contexts can differ in irrelevant dimensions.

---

## WHS Mobile Device Flows (ProcessGuide)

New or extended warehouse app flows must use the **ProcessGuide framework**. Flag new flows built on
the legacy `WhsWorkExecuteDisplay` state-machine classes.

### Object Model Rules

| Class | Role | Review focus |
|---|---|---|
| `ProcessGuideController` | Entry point; owns session state, initial step | `initialStepName()`, factories |
| `ProcessGuideStep` / `ProcessGuideStepWithoutPrompt` | One flow unit | prompts vs. execution split |
| `ProcessGuidePageBuilder` | Builds page controls | `addDataControls()` / `addActionControls()` |
| `ProcessGuideNavigationAgent` | Decides next step | `calculateNextStepName()` |
| `ProcessGuideNavigationAgentAbstractFactory` | Maps step → agent | switch coverage |

- Prompt/validation logic belongs in the step's `validateControls()` — read input from `processingResult.fieldValues`, throw `error(...)` with a clear message on invalid scans. Flag validation buried in page builders or execution steps.
- Execution/posting logic belongs in a `ProcessGuideStepWithoutPrompt.doExecute()` — flag posting inside a prompt step.
- `ProcessGuideNavigationAgent` has **no controller member** — agents needing session state must take the controller via constructor, and the factory must pass it. Flag agents that assume an inherited controller.
- Navigation agent factory `switch (stepName)` must cover every step in the flow — a missing case dead-ends the flow.

### Session State (Pass Keys)

- Cross-step state lives in the `WhsrfPassthrough` pass — define custom keys in a static `*DataTypeNames` constants class; flag inline string literals as pass keys and reuse of standard framework keys for custom values (collisions).
- **Clear stale pass values** when a new line/work iteration starts — flag loops that don't remove prior scanned/confirmed keys (users must re-scan).
- Type-match lookups: `lookupStr` vs `lookupReal` must match what was inserted; guard with `pass.exists(key)`.

### Execution Rules

- Only allow **partial quantities** when the downstream execution API supports them — otherwise enforce full quantity at validation time. Flag partial-qty prompts wired to full-qty-only execution paths (common in LP-driven flows).
- Confirmation pages must display the values that execution will actually use (pass values, with sensible fallbacks) — flag confirm screens showing expected values while execution reads scanned ones, or vice versa.
- New AxClasses must be added to the VS project (`.rnrproj`) and the model built/synced before runtime discovery — "metadata not found" at runtime usually means this step was skipped.
