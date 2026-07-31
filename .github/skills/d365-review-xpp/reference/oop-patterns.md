# X++ OOP Patterns — Code Review Checklist

Use this checklist to validate that X++ code follows proper OOP conventions and D365 F&O extensibility patterns.

---

## Class Structure

### Rules to Enforce

- Classes are `public` by default — explicit `public` is optional but allowed.
- Instance fields are **protected by default** — flag any `public` fields (creates tight implementation coupling).
- Fields must be exposed via accessor (`getX()` / `setX()`) or `parm` methods, never directly.
- **`parm` pattern** must use a default parameter for get/set:
  ```xpp
  public int parmX(int _x = x)
  {
      x = _x;
      return x;
  }
  ```

---

## Construction Pattern (Required)

Business and domain classes must follow the standard construction pattern. Flag violations **only on these classes**:

1. Constructor (`new`) must be **protected** — flag `public new()`.
2. Must provide a **public static `construct()`** factory method as the entry point.
3. Use an `init()` method for post-construction initialization when needed.

**Exception — framework-instantiated classes**: Classes that the D365 runtime instantiates via reflection require a callable (public or default) constructor and must NOT be flagged. Common examples:
- `SysOperationServiceController` subclasses (batch framework calls `new()` directly; service wiring lives there by design).
- `RunBaseBatch` subclasses.
- Workflow event handler classes.
- Event handler classes decorated with `[DataEventHandler]` or `[SubscribesTo]`.

Do not apply the protected-constructor rule to any of these framework entry-point classes.

### Correct Pattern

```xpp
class Point
{
    real x;
    real y;

    protected void new(real _x = 10, real _y = 10)
    {
        x = _x;
        y = _y;
    }

    public static Point construct(real _x, real _y)
    {
        Point p = new Point(_x, _y);
        return p;
    }
}
```

---

## Interfaces

### Rules to Enforce

- Declared with the `interface` keyword; implemented with `implements`.
- A class can implement **multiple interfaces**.
- All interface methods are implicitly `public` — flag explicit access modifiers on interface method declarations.
- Interfaces cannot contain field declarations or implementation — only method signatures. Flag violations.
- A class that `implements` an interface **must** provide a body for every method — the compiler enforces this.

---

## Inheritance

### Rules to Enforce

- Use `extends` for single inheritance. X++ supports **single inheritance only** — flag multiple inheritance attempts.
- No explicit `override` keyword is required — defining a method with the same name and parameters in a subclass automatically overrides the base.
- **Always call `super()` in table method overrides** (`insert`, `update`, `delete`, `initValue`, `validateWrite`, etc.) unless deliberately suppressing base behavior. Flag missing `super()` calls.
- `abstract` class: cannot be instantiated directly. Flag `new` calls on abstract classes.
- `abstract` method: declares signature only — must be implemented in every concrete subclass.
- `final` class: cannot be subclassed. Flag attempts to extend final classes.
- `final` method: cannot be overridden.
- `internal` class/method: scoped to the current **model/package** — invisible to other models.
- All tables implicitly extend `Common`. `Common` cannot be instantiated.

---

## Methods

### Rules to Enforce

- Mark methods `final` when they must not be overridden.
- Methods with no access modifier are implicitly `public`.
- When overriding, the method must be **at least as accessible** as the base method.
- **Parameter naming convention**: prefix parameters with `_` (e.g., `_accountNum`, `_value`). Flag parameters without the underscore prefix.
- Use `prmIsDefault(_param)` to detect whether an optional parameter was explicitly passed.
- `display` modifier: return value shown read-only on a form/report (not stored in DB).
- `edit` modifier: return value shown on a form and can be modified by the user.
- Use `SysObsolete` attribute for deprecated methods:
  ```xpp
  [SysObsolete("Use newMethod() instead.", true)]  // true = error, false = warning
  ```

### Static Constructors and Finalizers

- **Static constructor** (`typeNew`): parameter-less static method called automatically **once per session** before any other call. Never call it explicitly. Flag explicit `typeNew()` calls.
- **Finalizer** (`finalize()`): destructor by convention only. The GC does **not** call it automatically. Flag code that relies on `finalize()` for guaranteed resource release.

---

## Extension Classes (Chain of Command)

### Rules to Enforce

- Extension class must be decorated with `[ExtensionOf(classStr(...))]`, `[ExtensionOf(tableStr(...))]`, or the appropriate compile-time function for the target object type. Flag missing `[ExtensionOf]` attribute.
- Extension class must be `final`. Flag extension classes that are not declared `final`.
- Extension class must be named with `_Extension` suffix. Flag non-conforming names.
- CoC wrapper methods mirror the signature of the method being wrapped — instance methods wrap instance methods, and static methods wrap static methods. Flag a mismatch (e.g., a static wrapper on an instance method or vice versa).
- Extension methods can access **public and protected** members of the target type. Flag attempts to access private members only.
- **Use `next` keyword** to call the next method in the chain (equivalent to `super()`). Flag missing `next` calls when wrapping existing methods.
- Follow naming guidelines to avoid ISV conflicts.
- **Overlayering is NOT supported** in D365 cloud — always use extensions/CoC. Flag any overlayering patterns.

### Correct CoC Pattern

```xpp
[ExtensionOf(classStr(SomeClass))]
final class SomeClass_Extension
{
    public void someMethod(str _param)
    {
        // pre-logic
        next someMethod(_param);
        // post-logic
    }
}
```

> **Note:** Event handler classes (decorated with `[DataEventHandler]` or `[SubscribesTo]`) use `public static` methods and are a distinct pattern from CoC extension classes. Do not confuse the two — a CoC wrapper for a static method is `public static` by necessity, but its presence inside a `[ExtensionOf]` class with a `next` call is what makes it CoC, not a static event handler.

For the full CoC rulebook — unconditional `next` rules, default parameters, `[Wrappable]`/`[Hookable]`, form-nested extensions (`formDataSourceStr`/`formControlStr`), and event handler patterns — see `extensibility.md`.

---

## Attribute Classes

### Rules to Enforce

- Attribute classes must extend `SysAttribute` (or a descendant).
- Attribute class names must end with the `Attribute` suffix.
- Constructor parameters must be **primitive literals** — no expressions or variables. Flag complex constructor arguments.
- Exceptions in attribute constructors are NOT thrown at decoration time — they are thrown when the attribute is first constructed at runtime. Flag potentially-throwing attribute constructors.

### Key Built-in Attributes

| Attribute | Purpose |
|---|---|
| `[SysObsolete("msg", true)]` | `true` = compile error; `false` = warning |

---

## Extensible Enums

Enum values on extensible enums are **auto-assigned at deployment time** — code can never
depend on their integer values.

### Rules to Enforce

- **No relational comparisons** on extensible enum values — `MyEnum::Value1 > MyEnum::Value2` is not supported (the compiler reports comparisons and int conversions as errors).
- **Flag `enum2int` / int-to-enum conversions** on extensible enums: hardcoded integer values in comparisons, query ranges, view ranges, or persisted storage all break when values are reassigned.
- Don't use extensible enum values as array indexes or in arithmetic.
- `switch` blocks over extensible enums must be extension-friendly: extract per-value logic into small (wrappable) methods so CoC can handle added values, and design the `default` case so an extension can take over — flag a throwing `default` that no extension can bypass.
- For construct-by-enum factories, prefer the **SysExtension framework** over a `switch` — flag new factory switches on extensible enums.
- Use the `in` keyword with an extensible container for query ranges over enum values.
- **Do NOT make an enum extensible when element order/value is semantically meaningful** (status progressions like Draft → Approved → Completed) — flag `IsExtensible` on such enums.
- Enums support ~250 elements — flag making a large enum extensible (additions by extensions can exceed the limit).

---

## Breaking Changes (Shared Models / ISV Code)

When reviewing changes to code that other models or ISVs extend, flag these as breaking:

- Reducing accessibility (`public` → `protected`/`private`/`internal`) of a method, field, or class.
- Removing or renaming any public/protected artifact (method, class, table, field, delegate, EDT).
- Changing a method signature — including adding a mandatory parameter or changing the return type. Add new optional parameters or a new overload-style method instead.
- Making a previously wrappable method `final`, `[Hookable(false)]`, or `[Wrappable(false)]`.
- Removing a delegate or changing its parameters — subscribers break silently.
- Deleting values from an enum, or changing base enum values.

The **compatibility checker tool** can detect metadata breaking changes against a baseline
release — recommend it for shared-model PRs.

---

## Coding Style Conventions

Flag violations of these naming conventions:

| Element | Convention | Example |
|---|---|---|
| Parameters | Prefix with `_` | `_custAccount`, `_amount` |
| Local variables | camelCase, no prefix | `journalTable`, `custTrans` |
| Class fields | camelCase, no prefix | `fromDate`, `toDate` |
| Static/class methods | `ClassName::methodName()` | `CustTable::find()` |
| Instance methods | `object.methodName()` | `rental.validate()` |
| Extension classes | `TargetClass_Extension` | `SalesTable_Extension` |

- Add XML doc comments to public methods.
- Keep methods short and focused — extract helpers for reusable sub-logic.
- Prefer `const` over `#define` macros everywhere.
