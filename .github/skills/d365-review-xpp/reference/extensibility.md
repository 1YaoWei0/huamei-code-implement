# X++ Extensibility — CoC & Event Handlers — Code Review Checklist

Use this checklist for code that customizes existing objects: Chain of Command (CoC) wrappers,
event handlers, form extensions, and pre/post handlers. Basic extension-class requirements
(`[ExtensionOf]`, `final`, `_Extension` suffix) are in `oop-patterns.md` — this file is the
detailed rulebook.

---

## Chain of Command — Core Rules

CoC can wrap **public and protected** methods of classes, tables, data entities, and forms.

### Rules to Enforce

- **Signature match**: the wrapper must have the same signature as the wrapped method — same parameters, same return type. Instance methods wrap instance methods; static wrappers need the `static` keyword.
- **Default parameters**: the wrapper's signature must **omit the default value**. Wrapping `void salute(str _message = "Hi")` is written as `void salute(str _message)` — flag a wrapper that restates the default.
- **Static methods on forms cannot be wrapped** — a form class isn't a normal class; static methods on forms have no semantics. Flag `static` CoC wrappers inside `[ExtensionOf(formStr(...))]` classes.
- **Constructors cannot be extended.** A `new()` method on an extension class is the extension class's *own* constructor — it must be public and take no arguments. Flag any attempt to wrap `new`.
- Extension classes can access **public and protected** members (fields and methods) of the target — flag workarounds (reflection, duplicated state) used to reach members that are actually accessible.

### The `next` Call — Must Be Unconditional

Wrapper methods must always call `next` so the chain reaches the original implementation. The compiler enforces that `next` is a first-level statement:

- **No conditional `next`** — flag `next` inside an `if` statement.
- **No `next` in loops** — `while`, `do-while`, `for`.
- **No `return` before `next`.**
- **No `next` inside logical expressions** (`&&`/`||` short-circuiting means execution isn't guaranteed).
- `next` inside `try/catch/finally` **is allowed** (Platform update 21+) — standard exception handling and cleanup around the chain is fine.
- **Exception**: methods attributed `[Replaceable]` may skip or conditionally call `next` — the compiler doesn't enforce the call. Extenders should still only *conditionally* break the chain; flag a replaceable wrapper that never calls `next` without clear justification.

```xpp
[ExtensionOf(classStr(BusinessLogic1))]
final class BusinessLogic1_Extension
{
    str doSomething(int _arg)
    {
        // pre-logic
        var s = next doSomething(_arg);
        // post-logic
        return s;
    }
}
```

### Wrappability Attributes

| Attribute on base method | Effect |
|---|---|
| `[Hookable(false)]` | Blocks **both** CoC wrapping and pre/post handlers |
| `[Hookable(true)]` | Applies only to pre/post handlers — does **not** influence CoC |
| `final` | Not wrappable — unless marked `[Wrappable(true)]` |
| `[Wrappable(false)]` | Not wrappable, even if public/protected and non-final |
| `[Wrappable(true)]` | Wrappable, even if `final` |

Flag CoC wrappers targeting methods the author marked `[Hookable(false)]` / `[Wrappable(false)]` — the intent was to forbid exactly this.

### Wrapping in a Derived-Class Extension

An extension of a derived class can wrap a method defined only on its base class — the wrapper then fires **only for instances of that derived class** (and its subclasses), not for the base or sibling classes. This is a feature (scoping the wrap), but flag it when the author clearly intended to intercept *all* instances — they must extend the base class instead.

---

## CoC on Forms and Form-Nested Concepts

- `[ExtensionOf(formStr(...))]` can wrap only **root-level** form methods (e.g., `init`, `run`, `close`) — not methods of nested classes.
- Form-nested concepts each need their **own extension class** with the matching compile-time function:

| Nested concept | Attribute |
|---|---|
| Data source | `[ExtensionOf(formDataSourceStr(FormName, DataSourceName))]` |
| Data field | `[ExtensionOf(formDataFieldStr(FormName, DataSourceName, FieldName))]` |
| Control | `[ExtensionOf(formControlStr(FormName, ControlName))]` |

```xpp
[ExtensionOf(formDataSourceStr(FormToExtend, DataSource1))]
final class FormToExtendDataSource1_Extension
{
    public boolean validateWrite()
    {
        boolean ret;
        ret = next validateWrite();
        return ret;
    }
}
```

### Rules to Enforce

- In nested-concept CoC, the `next` call is equivalent to the form's `super()` — same missing-`super()` discipline applies (see `table-patterns.md`).
- **You can only wrap methods defined by the base behavior of the nested type** (the system-defined overridable methods). Flag CoC that targets a developer-written method on a nested control/data source.
- **Critical trap**: CoC on *purely X++* methods of form-nested types **compiles but is never invoked at runtime**. Flag it — the author will believe their extension works when it silently doesn't. (Wrapping system-defined methods like `init`/`validateWrite`/`clicked` works as of Platform update 16.)
- The base module does **not** need recompiling to CoC its forms' nested concepts — don't accept "we must rebuild ApplicationSuite" as a justification for other approaches on this point alone.

---

## Event Handlers

### Getting the Signature Right

The Visual Studio designer exposes an **Events** node on tables, forms, form data sources, and form controls. **Copy event handler method** generates the exact attribute + signature. Flag hand-typed handler signatures that deviate from the generated shape — a wrong signature can mean the handler never fires.

### Table Data Events

```xpp
[DataEventHandler(tableStr(FMVehicle), DataEventType::ValidatedWrite)]
public static void FMVehicle_onValidatedWrite(Common _sender, DataEventArgs _e)
{
    ValidateEventArgs validateArgs = _e as ValidateEventArgs;
    FMVehicle vehicle = _sender as FMVehicle;

    if (vehicle.NumberOfCylinders > 8)
    {
        validateArgs.parmValidateResult(checkFailed("Invalid number of cylinders."));
    }
}
```

- Handlers are `public static`; first parameter `Common`, cast with `as` to the table type.
- Cast `DataEventArgs` to the event-specific subclass (e.g., `ValidateEventArgs` for validation events) to read/write the result — flag validation handlers that `throw` instead of setting `parmValidateResult()`.
- Basic Inserting/Updating/Deleting rules are in `table-patterns.md`.

### Form, Data Source, Data Field, and Control Events

```xpp
// Form data source event (Platform update 7+)
[FormDataSourceEventHandler(formDataSourceStr(FMRental, FMRental), FormDataSourceEventType::ValidatingWrite)]
public static void FMRental_OnValidatingWrite(FormDataSource _sender, FormDataSourceEventArgs _e)
{
    FormDataSourceCancelEventArgs args = _e as FormDataSourceCancelEventArgs;
    FMRental record = _sender.cursor() as FMRental;

    if (args && record.StartMileage == 1)
    {
        args.cancel(!checkFailed("Start Mileage = 1 is not allowed"));
    }
}

// Form data field event
[FormDataFieldEventHandler(formDataFieldStr(FMRental, FMRental, StartMileage), FormDataFieldEventType::Validating)]
public static void StartMileage_OnValidating(FormDataObject _sender, FormDataFieldEventArgs _e)
{
}

// Form control event
[FormControlEventHandler(formControlStr(FMRental, AddLine), FormControlEventType::Clicked)]
public static void AddLine_OnClicked(FormControl _sender, FormControlEventArgs _e)
{
}
```

### Rules to Enforce

- Reach the record via `_sender.cursor()` cast to the table type — flag handlers that re-select the record from the database.
- **Cancelable events**: cast the args to the `*CancelEventArgs` subclass and call `args.cancel(...)` — flag handlers on `Validating*` events that show an error but never cancel (the operation proceeds anyway).
- From a control handler, reach the form via `_sender.formRun()`; reach data sources via `formRun.dataSource(formDataSourceStr(FormName, DataSourceName))` — flag hardcoded data source name strings.
- Cast `_sender` to the concrete control type (`FormButtonControl`, `FormStringControl`, ...) with `as` before using control-specific members.

### Delegates and Pre/Post Handlers

- `[SubscribesTo(classStr(...), delegateStr(...))]` binds a handler to a delegate. **Subscriber execution order is not guaranteed** — flag subscribers that depend on running before/after another subscriber.
- `[PreHandlerFor(...)]` / `[PostHandlerFor(...)]` with `XppPrePostArgs` exist **for backward compatibility**. Microsoft notes they break easily when the wrapped method's parameters change or it stops being called. **Prefer CoC** — flag new pre/post handlers where CoC can wrap the same method.

---

## Choosing CoC vs. Event Handlers

- **CoC** when you need to: change or wrap the return value, run logic strictly before *and* after with shared state, or access protected members. CoC follows the method contract and survives signature-compatible refactoring better.
- **Event handlers** when you only react to a framework event, especially cancelable validation events, or when the target is an event/delegate rather than a method.
- Either way, keep handlers/wrappers thin — delegate real logic to a testable class. Flag business logic bodies written directly inside handlers.

---

## Extension Display/Edit Methods

New `display`/`edit` methods for an existing table go in a **static class** with the `_Extension` suffix; the first parameter is the table buffer:

```xpp
public static class FMVehicle_Extension
{
    public static display int cupHoldersDisplay(FMVehicle _vehicle)
    {
        return 7;
    }
}
```

- Bind the form control with **Data Source** = the table and **Data method** = `FMVehicle_Extension::cupHoldersDisplay`.
- Cache expensive display methods used in grids with `[SysClientCacheDataMethodAttribute(true)]` — see `performance-caching.md`.

---

## Key Rules Summary

1. `next` is unconditional, first-level, exactly once — only `[Replaceable]` targets may break the chain, and then only conditionally.
2. Wrapper signatures match the base exactly; default parameter values are omitted.
3. Respect `[Hookable(false)]` / `[Wrappable(false)]` / `final` — they are the author saying "don't".
4. Form-nested CoC uses `formDataSourceStr`/`formDataFieldStr`/`formControlStr`; CoC on purely X++ nested-type methods silently never runs.
5. Generate handler signatures with "Copy event handler method"; cancel cancelable events via `*CancelEventArgs.cancel()`.
6. Prefer CoC over pre/post handlers; keep all handlers thin.
