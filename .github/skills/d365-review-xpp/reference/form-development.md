# X++ Form Development — Code Review Checklist

Use this checklist to validate form patterns, layout, and UI best practices in D365 F&O.

---

## Form Patterns — Selection Guide

Every form **must** have a pattern applied. Flag forms without a pattern applied.

| `Form.Design.Style` | Pattern |
|---|---|
| `DetailsFormMaster` | **Details Master** — complex entity with FastTabs |
| `DetailsFormTransaction` | **Details Transaction** — header + lines |
| `Dialog` | **Dialog** — gather information from user |
| `DropDialog` | **Drop Dialog** — small flyout (< 5 fields) |
| `FormPart` (fields) | **FactBox Card** |
| `FormPart` (grid) | **FactBox Grid** |
| `ListPage` | **List Page** — browsable grid with FactBoxes |
| `Lookup` | **Lookup** — picker control |
| `SimpleList` | **Simple List** — < 10 fields, grid-only |
| `SimpleListDetails` | **Simple List & Details** — nav list + detail |
| `TableOfContents` | **Table of Contents** — settings/parameter forms |
| `Workspace` | **Operational Workspace** |

### Flag These Mismatches

- `DetailsFormMaster` but has line detail → likely `DetailsFormTransaction`.
- `SimpleList` but has many FactBoxes → likely `List Page`.
- `SimpleListDetails` but only a grid → likely `Simple List`.
- `Pattern=Unspecified` or `Pattern=Custom` count should be 0. Flag non-zero.

---

## Layout Properties

### Container Types

| Container | Description |
|---|---|
| `Form.Design` | Root — special container |
| `Group` | General-purpose; nests as needed |
| `Tab` | Contains `TabPage`; `Tab.Style` controls appearance |
| `ButtonGroup` | Container for buttons only |

### ArrangeMethod

| Value | Behavior |
|---|---|
| `Vertical` | Default for Groups. Stack top-to-bottom. |
| `HorizontalLeft` | Left-aligned horizontal row. |
| `HorizontalWrap` | Fixed 280px columns with wrapping. Default for Panorama. |

### ColumnsMode

| Value | Behavior |
|---|---|
| `Fixed` | Developer specifies exact column count. |
| `Fill` | Auto-generated columns for responsive layout. |

### HeightMode / WidthMode

| Value | Behavior |
|---|---|
| `SizeToAvailable` | Fill all available space. Default for Grids/Tabs. |
| `SizeToContent` | Sized to contents. Default for Groups. |
| `Manual` | Fixed pixel size. **Flag this — doesn't adapt.** |

### Layout Rules to Enforce

- **Never nest `ColumnsMode=Fill` containers.** Flag nested Fill containers.
- Don't set `SizeToAvailable` on children of a `Fill` container.
- `Fill` containers must have `WidthMode=SizeToAvailable`.
- Use `Breakable=No` to prevent field splitting across columns.
- **Flag `Manual` height/width** — use `SizeToContent` or `SizeToAvailable`.

---

## Filtering

### QueryFilter vs QueryRange

- Use **`QueryFilter`** for outer-joined data sources. Flag `QueryRange` on outer joins (produces incorrect results).
- Use **`QueryRange`** for inner-joined or root data sources.

### Filter Pane

- Add empty ranges in `form.init()` to ensure fields appear in the Filter pane.
- Control visibility with `RangeStatus`: `Open` (editable), `Locked` (visible, not editable), `Hidden` (invisible).

---

## Messaging APIs

### Legacy APIs (still supported)

- `info()` → blue message bar
- `warning()` → yellow message bar
- `checkFailed()` → yellow; returns false
- `error()` → red message bar
- Use `Box::okCancel()` for interrupting errors requiring immediate response.

### Message API (lifecycle control)

- Use `Message::Add` / `Message::Remove` for persistent messages with explicit lifetime.
- Use `Message::AddAction` for navigable action messages (v10.0.10+).

### SystemNotificationsManager

- Use for async completion notifications (batch exports, etc.).
- Must include `RuleId` (v10.0.23+). Flag missing RuleId.

---

## Action Controls

### Button Types

| Type | Use |
|---|---|
| `Button` | Full custom code |
| `CommandButton` | Specific command/task |
| `MenuItemButton` | Navigate to / run a menu item |
| `DropDialogButton` | Opens a flyout Drop Dialog |
| `MenuButton` | Flyout list of other buttons |

### Action Pane Rules

- Max **10 tabs** on a Standard Action Pane. Flag more than 10.
- **1–8 actions per group**. Flag groups with more than 8.
- **First tab** = home tab, named after the entity (singular). Must contain **New** and **Maintain** groups.
- Actions on Action Pane apply to the **whole entity** — use local Toolbars for sub-section actions.
- Remove duplicated system buttons from custom tabs.
- All button images must use **Symbol font** (`ImageLocation=Symbol`). Flag embedded resource images.

---

## General Form Rules

### Form State and Caption

- Set `Form.Design.ViewEditMode = Edit` explicitly when form must always open in edit mode.
- Set `TitleDataSource` on the design node instead of programmatic caption.
- Caption must be under 30 characters if set in code.

### Labels

- All labels must be in **sentence case**. Framework renders group labels in ALL CAPS automatically.
- Use label keys (`@FLM105`) — **flag hardcoded display strings**.

### Field States

| State | When to Use |
|---|---|
| `Enabled=No` | Data not valid in current state (grayed, skipped in tab) |
| `Readonly=Yes` | Data valid but cannot be edited (included in tab order) |
| `ViewEditMode=View` | Value can never be edited |

- Prefer `Enabled=No` over `Readonly=Yes` when field becomes irrelevant.
- If a field can never be enabled, **hide it** instead of leaving disabled.

### Mandatory Fields

- Mark mandatory in metadata: **Table → Data Source → Form field** (priority order).
- Set mandatory programmatically when it depends on record state.

### Grid Guidelines

- Default sort: first column, ascending.
- Amount/numeric columns on the **right**, right-aligned.
- Set `InsertIfEmpty=No` on root data source when form opens in View mode.

### FastTab Guidelines

- First FastTab fully visible without scrolling.
- Fields flow across (not down) the FastTab.
- FastTabs display summary fields in collapsed header.

### Form Extensions (Customizing Existing Forms)

- Customize existing forms through a **form extension** (`FormName.Extension`) — add controls, tab pages, and data sources there. Overlayering is not supported; flag copied-and-modified forms.
- New controls bind to table-extension fields via **Data Source + Data Field**, or to an extension display method via **Data Source + Data method** = `TableName_Extension::methodName` (see `extensibility.md`).
- Code against an existing form goes in CoC wrappers (root-level form methods, or `formDataSourceStr`/`formControlStr` extensions for nested concepts) or event handlers — the full rulebook, including the trap where CoC on purely X++ nested-type methods silently never runs, is in `extensibility.md`.
- Respect the base form's pattern when extending — a control added somewhere that violates the applied pattern (e.g., a grid inside a Details Master header group) fails pattern validation.

### Lookup Rules

- Use `performFormLookup(formRun)` — not `run()`. Flag `run()` for lookups.
- **Do not use `SelectedControl()`** to find the host control. Use `selectTarget()` or `SysTableLookup::getCallerControl(args)`.
- **Never open a slider dialog from a lookup** — incompatible with type-ahead.
