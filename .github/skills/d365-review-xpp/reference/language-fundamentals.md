# X++ Language Fundamentals — Code Review Checklist

Use this checklist to validate that X++ code follows proper syntax and best practices for language-level constructs.

---

## Variables and Data Types

### Rules to Enforce

- Variables must be declared as close to their point of use as possible with the smallest scope necessary.
- `var` is only acceptable when the type is obvious from the initialization expression (e.g., `var customer = CustTable::find(...)` is OK; `var result = someMethod()` is NOT — type is ambiguous).
- **`const` over macros**: All new code must use `const` instead of `#define`. Constants support IntelliSense, cross-references, access modifiers, and debugger visibility. Flag any new `#define` usage.
- **`const` vs `readonly`**: `const` must be assigned at declaration and never changed. `readonly` can be assigned at declaration OR in the constructor but never again. Flag `const` used where the value is only known at construction time (should be `readonly`).
- **No macros in class declarations**: Macros defined in class declarations cause a compiler performance hit and unexpected scoping behavior. Flag these.
- `.NET IDisposable objects` must be wrapped in `using` blocks to guarantee disposal even on exception.
- **Variable shadowing is a compile error** in X++ — the compiler prevents declaring a variable with the same name as one in an enclosing scope. Flag any code that appears to attempt shadowing.
- `using` statements for .NET namespaces/classes belong at the top of the **file** (before the class declaration).

### Null Equivalents by Type

Flag code that checks for `null` on primitive types — X++ primitives have typed null equivalents:

| Type | Null Equivalent |
|---|---|
| Date | `1900-01-01` |
| Enum | Element with value `0` |
| Integer | `0` |
| Real | `0.0` |
| String | `""` |
| Time | `00:00:00` |
| UtcDateTime | Any value with date portion `1900-01-01` |

---

## Casting

### Rules to Enforce

- **Always use `as` for downcasts** — flag any implicit downcast assignment.
- **Always test with `is` before casting with `as`** when the type is uncertain.
- **`==` on objects compares references, not content** — flag when `.equal()` should be used instead.
- **Table downcast pitfall**: An invalid `as` downcast on a table produces an unusable non-null entity (NOT null like class downcasts). Dereferencing will halt the program. Flag unguarded table downcasts.
- **Avoid late binding on `Object` and `FormRun`**: The compiler does not validate method calls on these types. Calls are resolved at runtime via reflection (slower). Flag where typed variables could be used instead.

---

## Operators and Expressions

### Rules to Enforce

- **Use explicit parentheses** in complex expressions — X++ operator precedence differs from C# and Java.
- `++` / `--` prefix and postfix behave identically in X++ — no distinction. Flag code that relies on prefix/postfix ordering semantics.
- **`like` operator wildcards**: `*` = zero or more chars, `?` = exactly one char. File paths need four backslashes: `"\\\\Classes\\\\MyClass"`.
- Use `&&` / `||` for logical operators; `&` / `|` / `^` for bitwise. Flag mixed usage.
- Use `DIV` and `MOD` keywords for integer division and remainder (not `/` and `%` for integer math).
- **String comparisons with `==` are case-insensitive by default** in X++. Flag code that assumes case-sensitive string comparison with `==`.

### `round()` vs. `decRound()`

- `round(amount, 0.01)` = round to nearest **multiple** (`0.01` = cent, `0.05` = nickel).
- `decRound(amount, 2)` = round to **2 decimal places**.
- `round(amount, 2)` rounds to the nearest multiple of `2`, **not** to 2 decimal places.

**Review rule:** Do not flag fractional literals in `round()`. Instead, flag:

- `round(amount, 2)` / `round(amount, 3)` when decimal-place rounding was intended.
- `decRound(amount, 0.01)` / `decRound(amount, 0.05)` because `decRound()` expects an integer decimal count.

**Quick examples:**

| Intent | Correct |
|---|---|
| Nearest cent | `round(amount, 0.01)` |
| Nearest nickel | `round(amount, 0.05)` |
| 2 decimal places | `decRound(amount, 2)` |

### Operator Precedence (highest to lowest)

X++ precedence does NOT follow C#/Java grouping. The official groups are:

| Priority | Operator group | Operators |
|---|---|---|
| 1 (highest) | Unary | `-` (negation), `~`, `!` |
| 2 | Multiplicative, shift, bitwise AND, bitwise XOR | `*`, `/`, `%`, `DIV`, `<<`, `>>`, `&`, `^` |
| 3 | Additive, bitwise OR | `+`, `-`, `|` |
| 4 | Relational and equality | `<`, `<=`, `==`, `!=`, `>`, `>=`, `like`, `as`, `is` |
| 5 | Logical AND / OR | `&&`, `||` |
| 6 (lowest) | Conditional | `? :` |

Operators in the same group have equal precedence and are evaluated **left to right**.

Key differences from C#/Java to flag:

- **`&&` and `||` have EQUAL precedence** and evaluate strictly left to right. In X++,
  `1 || 0 && 0` evaluates to `0` (in C# it would be `1`, because C# gives `&&` higher
  precedence). Flag any unparenthesized expression mixing `&&` and `||`.
- Shift (`<<`, `>>`) and bitwise `&`/`^` operators sit in the *multiplicative* group, and
  `|` sits in the *additive* group — they bind much tighter than in C-family languages.
- Assignment operators (`=`, `+=`, `-=`, `++`, `--`) are **statements** in X++, not
  expression operators — they have no place in expression precedence.

---

## Arrays and Containers

### Array Rules

- All array indexes are **1-based** (not 0-based). Flag 0-based indexing.
- Arrays support **only one dimension**. Flag attempts at multi-dimensional array syntax.
- Arrays can hold only a **single data type** and cannot store class objects.

### Container Rules

- Containers are **immutable** — any "modification" creates a new container. Flag high-frequency container updates in loops (use `List` instead).
- Containers are **pass-by-value** — assigning copies the entire container. Flag unintentional copies in performance-sensitive code.
- Container indexes are **1-based**. Flag 0-based `conPeek`/`conIns` calls.
- Containers **cannot store class objects** — flag attempts to do so.

### Collection Selection Guide

| Need | Correct Choice |
|---|---|
| Ordered list, add front/back | `List` |
| Key-value lookup | `Map` |
| Unique value membership test | `Set` |
| Named fields, mixed types | `Struct` |
| Object array by index | `Array` (collection class) |
| Mixed primitives, DB storage | `container` |
| Same-type primitive array | `array` (language type) |

---

## Statements and Control Flow

### Rules to Enforce

- **Every `switch` case must have `break`**. Group multiple values with comma-delimited case values instead of fall-through: `case 10, 20, 30:`.
- Use `while select` over `select` + repeated `next` for traversing multiple records.
- **Do NOT use `firstOnly` with `next`** — flag this combination.
- In a `while select`, the `where` boolean expression is evaluated **once** before the first iteration — not on every loop pass. Flag code that assumes per-iteration re-evaluation.
