# X++ Performance & Caching — Code Review Checklist

Use this checklist to validate caching strategy, temp table selection, and query efficiency in X++ code.
For set-based DML, transaction discipline, and select keyword rules, see `data-access.md` — do not duplicate those findings here.

---

## Table Caching (CacheLookup Property)

### Cache Levels

| Level | Behavior | Appropriate for |
|---|---|---|
| `None` | No caching; every select hits the database | Staging tables, high-churn logging tables |
| `NotInTTS` | Cached, but the cache is bypassed inside a transaction so reads are consistent | Frequently updated master data (e.g., CustTable pattern) |
| `Found` | Successful primary-key selects are cached | Stable master data |
| `FoundAndEmpty` | Like `Found`, but not-found results are also cached | Lookups where misses are common and meaningful |
| `EntireTable` | Whole table replicated server-side per company | Small parameter/group tables (`TableGroup = Parameter`/`Group`) |

### Rules to Enforce

- Parameter and group tables should have `CacheLookup = EntireTable` (or `FoundAndEmpty`). Flag parameter tables with `None`.
- **Record caching applies only when the `where` clause has equality predicates on all fields of the caching key** (primary key; current versions also cache on unique indexes). A select on non-key fields always hits the database — don't assume it's cached.
- `select forUpdate` / `pessimisticLock` always bypasses the cache — never rely on cache semantics for update selects.
- **Do NOT put `EntireTable` on large or frequently changing tables** — the whole table is replicated and flushed on every modification. Flag `EntireTable` on transaction tables.
- `firstOnly` is ignored when the `EntireTable` cache can satisfy the select — don't write logic that depends on `firstOnly` limiting rows on an entire-table-cached table.
- Flag `disableCache(true)` without a comment explaining why the cache must be bypassed.

---

## RecordViewCache (Result-Set Cache)

For repeated scans of the same result set within one process:

```xpp
CustTrans custTrans;

select nofetch custTrans
    where custTrans.AccountNum == '1000';

RecordViewCache recordViewCache = new RecordViewCache(custTrans);

// Subsequent selects on custTrans matching the cached criteria are served from memory.
```

### Rules to Enforce

- Must use `select nofetch` when establishing the cache — flag a fetching select.
- The cache lives only as long as the `RecordViewCache` object and its buffer — flag code that expects it to survive across methods without passing both along.
- Only worthwhile when the same set is scanned multiple times; flag single-scan usage as pointless overhead.

---

## SysGlobalObjectCache (Cross-Session Cache)

AOS-wide cache shared across sessions. Typical pattern:

```xpp
SysGlobalObjectCache cache = classfactory.globalObjectCache();
container key = [curExt(), _accountNum];
container result = cache.find(classStr(MyClass), key);

if (result == conNull())
{
    // compute the value...
    cache.insert(classStr(MyClass), key, [value]);
}
```

### Rules to Enforce

- **The cache key must include every discriminator of the cached data** — flag keys that omit `curExt()`/company for company-specific data, or the user for user-specific data. Stale/cross-company bleed-through is the classic bug here.
- Use a unique scope string (conventionally the owning class name via `classStr()`).
- Cache only stable, expensive-to-compute values. Flag caching of data that changes within a session without an invalidation path (`cache.clear(scope)` or key versioning) when the source data changes.
- Never cache a table buffer's identity for later `update()` — cache values, not update intentions.

---

## Display Method Performance

- Keep display methods lightweight — no selects with joins per row in a grid. Flag selects inside display methods on high-volume grids.
- Cache grid display methods: `formDataSource.cacheAddMethod(tableMethodStr(MyTable, myDisplayMethod))`, or decorate the method with `[SysClientCacheDataMethodAttribute(true)]`.
- Prefer a **computed column on a view/entity** over a display method when the value must be sortable or filterable — display methods can't be used in WHERE or ORDER BY.

---

## Temp Table Selection (TableType)

| TableType | Backing | Use when |
|---|---|---|
| `InMemory` | Process memory/local file, no SQL | Small datasets, form-local scratch data |
| `TempDB` | Real SQL Server temp table | Joins with regular tables, set-based operations, larger volumes |

### Rules to Enforce

- **Flag joins between `InMemory` temp tables and regular tables** in performance-sensitive code — they can't execute on SQL Server and degrade to record-by-record processing. Use `TempDB`.
- `TempDB` tables support set-based DML (`insert_recordset`, `update_recordset`, `delete_from`) and SQL joins — prefer them for volume work.
- Share a `TempDB` table instance between buffers/objects with `linkPhysicalTableInstance()` — flag code that repopulates the same temp data instead of linking.
- A temp buffer's data lives with the buffer instance — flag code that declares a fresh buffer and expects previously inserted rows.

---

## Query Efficiency

### Rules to Enforce

- **Use field lists** when only a few columns are needed: `select AccountNum, CreditMax from custTable`. Caution: the buffer is partially populated — flag `.update()` or field access outside the list after a field-list select.
- **No selects inside loops** when a join expresses the same thing — flag nested `while select` over related tables (N+1 round trips); rewrite as a join.
- Use SQL aggregates (`sum`, `count`, `avg`, `minof`, `maxof` with `group by`) instead of accumulating in an X++ loop.
- Count with `select count(RecId)` — flag `while select` loops that only increment a counter.
- `crossCompany` without a company container queries **all** authorized companies — flag unbounded `crossCompany` in high-volume paths; pass `crossCompany : companiesContainer`.
- `forceSelectOrder`, `forceNestedLoop`, and `index hint` override the optimizer — flag any use without a comment justifying it (see `data-access.md` for the `allowIndexHint(true)` requirement).
- Ensure frequent query predicates are covered by an index on the table — flag new hot-path queries that filter on unindexed fields.
