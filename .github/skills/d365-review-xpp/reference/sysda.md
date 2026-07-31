# X++ SysDa Data Access API — Code Review Checklist

Use this checklist for code built on the SysDa classes. SysDa wraps the same data access the X++
compiler generates for select/DML statements, so it adds **no runtime overhead** (unlike
`QueryRun`) — but it also performs **no compile-time checking**, so review carries the burden the
compiler normally would. General select/transaction/set-based rules in `data-access.md` apply here too.

---

## When SysDa Is the Right Choice

| Scenario | Use |
|---|---|
| Static query, known at compile time | Plain `while select` (compiler-checked — preferred) |
| Query composed dynamically in code, or designed to be extended by other models | **SysDa** |
| Form data sources, user-adjustable filters, saved queries | `Query` / `QueryRun` (see `data-access.md`) |

- Flag SysDa used for a simple static query — a `while select` is safer (compile-time checked) and clearer.
- Flag `QueryRun` used for headless code-composed queries where SysDa or `while select` would avoid the overhead.

---

## Core Types

| Operation | Types |
|---|---|
| Select | `SysDaQueryObject`, `SysDaSearchObject`, `SysDaSearchStatement` |
| Update | `SysDaUpdateObject`, `SysDaUpdateStatement` |
| Insert | `SysDaInsertObject`, `SysDaInsertStatement` |
| Delete | `SysDaQueryObject`, `SysDaDeleteObject`, `SysDaDeleteStatement` |

---

## Select Pattern

```xpp
TestTable t;

var qe = new SysDaQueryObject(t);
qe.projection()
    .add(fieldStr(TestTable, intField))
    .add(fieldStr(TestTable, stringField));

qe.whereClause(new SysDaLessThanOrEqualsExpression(
    new SysDaFieldExpression(t, fieldStr(TestTable, intField)),
    new SysDaValueExpression(5)));

qe.orderByClause().addDescending(fieldStr(TestTable, intField));

var so = new SysDaSearchObject(qe);
var ss = new SysDaSearchStatement();

while (ss.findNext(so))
{
    // t holds the current row
}
```

### Fluent Builder Alternative

```xpp
SysDaQueryObjectBuilder::from(exampleTable)
    .firstOnly()
    .innerJoin(exampleJoinedTable)
    .where(exampleTable, fieldStr(ExampleTable, JoinedId)).isEqualTo(exampleJoinedTable, fieldStr(ExampleJoinedTable, ExampleId))
    .where(exampleTable, fieldStr(ExampleTable, ExampleNumber)).isEqualToLiteral(0)
    .toSysDaQueryObject();
```

The builder supports: joins (inner, outer, exists, notexists), aggregations (count, sum, avg, min,
max), comparisons (`==`, `<>`, `>`, `>=`, `<`, `<=`, `LIKE`, `IN`), order by, group by, and the
standard select hints (`firstOnly*`, `firstFast`, `reverse`, `forUpdate`, `noFetch`,
`forceSelectOrder`, `forceNestedLoop`, `forceLiterals`, `forcePlaceholders`, `repeatableRead`,
`optimisticLock`, `pessimisticLock`, `generateOnly`).

### Expression Rules

- Where clauses are built from `SysDaQueryExpression` subclasses (`SysDaEqualsExpression`, `SysDaNotEqualsExpression`, `SysDaLessThanExpression`, ...), combining `SysDaFieldExpression` and `SysDaValueExpression` operands.
- Multiple `.where(...)` calls on the builder are **ANDed** — for OR (or other compound logic), pass a `SysDaOrExpression`/`SysDaAndExpression` tree via `.wherever(...)` (builder) or `whereClause(...)` (query object). Flag chained `.where()` calls that were intended as OR.
- **`IN` filtering**: `SysDaInExpression` takes a `SysDaValueExpression` wrapping a **packed, strongly typed `Array`** (`array.pack()`) — flag containers or unpacked arrays.
- Use `fieldStr()` for every field reference — flag string literals (nothing validates them).

---

## DML Patterns

SysDa DML maps to **set-based statements** (`UPDATE_RECORDSET` / `INSERT_RECORDSET` /
`DELETE_FROM`) — all the set-based fallback and skip* rules in `data-access.md` apply.

### Update

```xpp
var uo = new SysDaUpdateObject(t);
uo.settingClause().add(fieldStr(TestTable, stringField), new SysDaValueExpression("fifty"));
uo.whereClause(...);

ttsBegin;
new SysDaUpdateStatement().update(uo);
ttsCommit;
```

### Insert

- `SysDaInsertObject.fields()` order **must match** the source `SysDaQueryObject.projection()` order — flag mismatches (silent wrong-column inserts).
- Literal source values go through `projection().addValue(...)`.
- Execute with `new SysDaInsertStatement().insert(insertObject)`.

### Delete

- Build a `SysDaQueryObject` selecting the rows, wrap in `SysDaDeleteObject`, execute with `new SysDaDeleteStatement().delete(deleteObject)`.

### DML Rules to Enforce

- **All SysDa DML inside `ttsBegin`/`ttsCommit`** — flag executions outside a transaction.
- The execution methods are `update()`, `insert()`, and `delete()` on the statement classes — **confirmed in AOT** on `SysDaUpdateStatement`, `SysDaInsertStatement`, `SysDaDeleteStatement` (`ApplicationPlatform`). Each class also has an `execute()` method, but it is marked `SysObsolete` (pointing callers to `update()`/`insert()`/`delete()`, or to `executeQuery()` for join-heavy insert/delete cases) — flag any new code calling `execute()` on these classes.

---

## Review Rules Specific to SysDa

- **No compile-time type checking** — a where clause comparing a GUID to an int compiles fine and fails at runtime. Verify operand types on every expression; this is the top SysDa defect class.
- Verify field/table names in every `fieldStr()` pairing match the buffer actually passed to the expression — mixing up buffers across joined tables compiles silently.
- `forceLiterals` via SysDa carries the same SQL-injection risk as in select statements — flag it (see `data-access.md`).
- Use `.toString()` on `SysDaQueryObject` / `SysDaUpdateObject` / `SysDaInsertObject` / `SysDaDeleteObject` (and the `generateOnly` hint) to inspect the generated statement when reviewing or debugging complex composition.
- Extensibility is SysDa's purpose: if a query is meant to be extended by other models, expose the query object through a wrappable method rather than building and executing it inside one private method.
