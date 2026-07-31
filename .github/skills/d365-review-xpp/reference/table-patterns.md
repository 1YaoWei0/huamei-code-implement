# X++ Table Design Patterns — Code Review Checklist

## Scope

Focus this checklist on:
- Table files (typically under `AxTable\` in the project structure).
- Related event-handler and extension classes (`*EventHandler`, `*Extension` naming patterns).
- Skip staging tables (`*Staging`), entity files, and non-table artifacts unless they contain bugs.

Read the **full file** (not just changed lines) so that missing methods and incomplete patterns are caught.

Only report genuine bugs, missing required patterns, or meaningful design issues. Do **not** comment on style, formatting, whitespace, or XML attribute ordering.

---

## Standard Table Method Overrides

### insert() Rules

- Auto-generate keys (number sequences) before `super()`.
- Always call `super()` unless deliberately suppressing base behavior. Flag missing `super()`.
- Use `NumberSeq::newGetNum()` with `extendedTypeNum()` for number sequence generation.

### modifiedField() Rules

- Always call `super(_fieldId)` first. Flag missing `super()`.
- Use `switch (_fieldId)` with `fieldNum()` compile-time functions — flag hardcoded field IDs.
- Call `initFrom*()` methods to populate dependent fields.

### validateWrite() Rules

- Capture `super()` return in `boolean ret`. Flag code that ignores super's return value.
- Use `checkFailed()` for validation messages (returns `false` automatically).
- Return `ret` at the end — flag early returns that skip super validation.

### update() Rules

- Always call `super()` unless deliberately suppressing base behavior. Flag missing `super()` — skipping it means system fields (`ModifiedBy`, `ModifiedDateTime`, `recVersion`) are not updated, OCC will malfunction, and CoC/event handlers won't fire.
- Flag any call to `doUpdate()` inside an `update()` override — `doUpdate()` bypasses event handlers (`onUpdating`/`onUpdated`), chain-of-command, and the `update()` call itself. Microsoft explicitly warns against this.
- Flag `update()` called without a preceding `select forUpdate` on the same buffer.
- Flag `update()` called outside a `ttsBegin/ttsCommit` scope.
- Note (informational): overriding `update()` causes any `update_recordset` on this table to fall back to row-by-row — document this as a performance implication if the table is high-volume.

### delete() Rules

- Always call `super()` unless deliberately suppressing base behavior. Flag missing `super()` — skipping it prevents configured Delete Actions (Cascade/Restricted), event handlers (`onDeleting`/`onDeleted`), and CoC from firing.
- Flag any call to `doDelete()` inside a `delete()` override — `doDelete()` bypasses all event handlers, chain-of-command, and the `delete()` call itself. Microsoft explicitly warns against this.
- Flag `delete()` called without a preceding `select forUpdate` on the same buffer.
- Flag `delete()` called outside a `ttsBegin/ttsCommit` scope.
- Check that child record integrity is handled — either via Delete Actions configured on the table's relations (Cascade/Restricted) or by explicit validation in the override before calling `super()`.
- When the deleted record owns a number from a **continuous** number sequence, check that the number is returned/released so it can be reused. Confirmed API **[verified in AOT, `NumberSeq` class in `ApplicationFoundation`]**: `NumberSeq::release(NumberSequenceCode _numberSequenceCode, Num _num, NumberSeqScope _scope = NumberSeqScopeFactory::createDefaultScope())` (returns `boolean`); it delegates to `NumberSeq::releaseNumber(RefRecId _numberSequenceId, Num _num)`.
- Note (informational): overriding `delete()` causes any `delete_from` on this table to fall back to row-by-row — document as a performance implication for high-volume tables.

### initValue() Rules

- Always call `super()` first. Flag missing `super()`.
- Set default field values for new records.

---

## static find() Pattern

Every table should have a static `find()` method. Flag tables missing this. Required structure:

- Accept the primary key field(s) as parameters.
- Accept `boolean _forUpdate = false` as the last parameter.
- Guard with `if (_keyField)` before executing select.
- Call `<tableBuffer>.selectForUpdate(_forUpdate)` before the select when `_forUpdate` is true.
- Use `firstOnly` in the select.
- Return the buffer (empty if not found).

---

## static findOrCreate() — Parameter Tables

For parameter/configuration tables (`TableGroup = Parameter`, `CacheLookup = EntireTable`):

- Use `selectForUpdate(_forUpdate)` before select.
- If record not found, insert a default within `ttsBegin/ttsCommit`.
- Provide an `initDefault()` method for default values.

---

## display Methods — Computed Fields

### Rules to Enforce

- Use `display` keyword for read-only computed values shown on forms/reports.
- Display methods are not stored in the database — flag attempts to use them in WHERE clauses.
- Keep display methods lightweight — avoid complex joins in high-volume grids.

---

## initFrom*() — Cross-Table Initialization

### Rules to Enforce

- Name pattern: `initFrom<SourceEntity>()`.
- Use the source table's static `find()` method to retrieve the related record.
- Only populate fields that derive from the source — don't overwrite user-entered data.
- Call from `modifiedField()` when the FK field changes.

---

## Number Sequence Patterns

### Auto-Generate on Insert

- Use `NumberSeq::newGetNum()` with a reference obtained via `NumberSeqReference::findReference(extendedTypeNum(...))`. Confirmed signature **[verified in AOT, `NumberSeqReference` class in `ApplicationFoundation`]**: `client server public static NumberSequenceReference findReference(ExtendedTypeId _edt, NumberSeqScope _scope = null)`. `NumberSequenceReference::findByDatatypeAndScope()` **does not exist** — confirmed absent from the class; `findReference()` is the only public static lookup (alongside instance method `findNumberSeqReference(NumberSequenceCode)`).
- Use `extendedTypeNum()` compile-time function — flag hardcoded EDT IDs.
- Use `NumberSeqScopeFactory::createDataAreaScope()` for company-scoped sequences.

### Module Registration

- Extend `NumberSeqApplicationModule` to register sequences for custom EDTs.
- Use `NumberSeqDatatype::newDataType(extendedTypeNum(...))` for each EDT.

### Form Integration (NumberSeqFormHandler)

- Lazy-initialize `NumberSeqFormHandler` in a method.
- Hook into datasource `create()` and `validateWrite()` events.
- Call `formMethodDataSourceCreatePre()` before `super()` and `formMethodDataSourceCreate()` after.

---

## Event Handler Patterns

The full event handler catalog — form/data source/data field/control events, cancelable
events, pre/post handlers, and CoC vs. event handler guidance — is in `extensibility.md`.

### Table Data Event Handlers

- Use `[DataEventHandler(tableStr(...), DataEventType::...)]` attribute.
- Handler methods must be `public static`.
- First parameter is `Common _sender` — cast with `as` to the target table type.
- Second parameter is `DataEventArgs _e`.
- Available DataEventTypes: `Inserting`, `Inserted`, `Updating`, `Updated`, `Deleting`, `Deleted`.
- Flag event handlers that modify data in `Inserted`/`Updated`/`Deleted` events (post-events) without proper transaction handling.

### Delegate Pattern

- Declare delegates with `delegate` keyword — body must be empty.
- Fire delegates by calling them as methods, passing an `EventHandlerResult`.
- Subscribers use `[SubscribesTo(classStr(...), delegateStr(...))]` attribute.
- Subscriber methods must be `public static`.
- Flag delegates with non-empty bodies.

---

## UnitOfWork Pattern

### Rules to Enforce

- Use `UnitOfWork` for batching multiple inserts/updates across related tables into a single save.
- Call `insertonSaveChanges()` for new records and `updateonSaveChanges()` for existing records.
- Call `saveChanges()` to commit atomically — no explicit `ttsBegin/ttsCommit` needed.
- Flag mixing UnitOfWork with explicit ttsBegin/ttsCommit (redundant/conflicting).

---

## SysPluginFactory Pattern

### Rules to Enforce

- Abstract base class provides a factory method using `SysPluginFactory::Instance()`.
- Concrete implementations decorated with `[ExportMetadataAttribute]` and `[ExportAttribute]`.
- Metadata key must match what the factory passes in `SysPluginMetadataCollection`.
- Use `identifierStr()` for the plugin identifier — flag hardcoded strings.

---

## Effective Dating (ValidTimeState)

### Rules to Enforce

- Table must have `ValidTimeStateFieldType = Date` (or `UtcDateTime`).
- Must have `ValidFrom` and `ValidTo` fields.
- Alternate key index must have `ValidTimeStateKey = Yes`.
- Alternate key index must have `ValidTimeStateMode` explicitly set to either `Gap` or `NoGap` — both are valid. `Gap` allows uncovered periods (e.g. a promotional price not active year-round); `NoGap` requires contiguous coverage (e.g. exchange rates that must always exist). Flag only if the mode appears to be unset or mismatched with the table's obvious business domain.
- Query using `validTimeState()` keyword — flag selects on time-state tables without this keyword.

---

## Naming Conventions

Flag violations of these naming patterns. When a repository defines stricter or different naming standards (via a `copilot-instructions.md` or equivalent), those repo-specific rules take precedence over the generic defaults below.

| Artifact | Pattern | Example |
|---|---|---|
| Tables | `<Prefix><Entity>` | `FMRental`, `FMVehicle` |
| Extension classes | `<TargetClass>_Extension` | `InventTable_Extension` |
| Event handler classes | `<Prefix><Subject>EventHandler` | `FMRentalEventHandler` |
| Temp tables | `Tmp<Prefix><Purpose>` | `TmpFMRentalsByCust` |
| EDTs (string ID) | `<Prefix><Concept>Id`, size 20 | `FMChargeTypeId` |
| EDTs (RecId FK) | `<Prefix><Concept>RecId`, extends `RefRecId` | `FMCustomerRecId` |
| Enums | `<Prefix><Concept>` | `FMReservationState` |
| Enum extensions | `<BaseEnum>.<Solution>Extension` | `OMOperatingUnitType.FleetManagementExtension` |
