---
name: d365-che-query-xrefdb
description: >
  Queries the local D365 F&O DYNAMICSXREFDB cross-reference database using sqlcmd with Windows
  Authentication. Use when looking up X++ object relationships — finding callers of a method,
  locating all subclasses of a base class, discovering where a table or field is referenced,
  tracing what a method calls, finding all overrides of a method, or identifying which model/module
  an object belongs to. Trigger whenever the user asks "where is X used", "what calls Y", "what
  extends Z", "find all references to", "who overrides", or any question about X++ object
  dependencies, usages, or inheritance — even if they don't mention DYNAMICSXREFDB or SQL by name.
---

# Query DYNAMICSXREFDB on localhost

Runs SQL against local **DYNAMICSXREFDB** via `sqlcmd` (Windows Auth) to answer X++ cross-reference
questions. **CHE only.**

---

## Step 0 — Environment & Tool Check (run first, every time)

```powershell
$isCHE = [bool]((Get-PSDrive -PSProvider FileSystem).Root |
    Where-Object { Test-Path (Join-Path $_ 'AosService\PackagesLocalDirectory') } |
    Select-Object -First 1)
if (-not $isCHE) { throw "FATAL: CHE not confirmed. This skill is CHE-only. Aborting." }
Write-Host "CHE confirmed." -ForegroundColor Green

$sqlcmd = Get-Command sqlcmd -ErrorAction SilentlyContinue |
          Select-Object -ExpandProperty Source
if (-not $sqlcmd) {
    $fallback = 'C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE'
    if (Test-Path $fallback) { $sqlcmd = $fallback } else { throw "sqlcmd not found." }
}
Write-Host "sqlcmd: $sqlcmd" -ForegroundColor Green
```

Store `$sqlcmd` and reuse it. All queries use: `& $sqlcmd -S localhost -E -d DYNAMICSXREFDB`

---

## Schema Reference

```
Names        — Id (int), Path (nvarchar 450), ProviderId (tinyint), ModuleId (smallint)
[References] — SourceId (int → Names.Id), TargetId (int → Names.Id), Kind (tinyint), Line (smallint), Column (smallint)
Modules      — Id (smallint), Module (nvarchar 255)   e.g. 'ApplicationSuite', 'MyCustomModel'
Providers    — Id (tinyint), Provider (nvarchar 255)  e.g. 'Xppc.exe', 'Metadata'
```

> **Note:** `[References]` must always be wrapped in square brackets — it is a SQL reserved word.

### Path format

Paths follow the pattern `/ObjectType/ObjectName` with optional sub-paths for members:

| Example path | Meaning |
|---|---|
| `/Classes/MyClass` | Class declaration |
| `/Classes/MyClass/Methods/myMethod` | Method on a class |
| `/Tables/SalesTable` | Table |
| `/Tables/SalesTable/Fields/SalesId` | Field on a table |
| `/Forms/SalesTable` | Form |
| `/Forms/SalesTable/DataSources/SalesTable` | Form data source |
| `/Enums/NoYes` | Enum |
| `/Edts/SalesId` | EDT |
| `/DataEntityView/SalesOrderHeaderV2Entity` | Data entity |

Object types in paths: `Classes`, `Tables`, `Forms`, `Enums`, `Edts`, `DataEntityView`,
`Maps`, `Queries`, `View`, `Report`, `MenuItemDisplay`, `MenuItemAction`, `SecurityPrivilege`, etc.

### Reference Kind values

| Kind | Meaning |
|---|---|
| 1 | Method/field invocation (source calls target) |
| 2 | Type reference (source references a type — table, EDT, class, etc.) |
| 3 | Implements interface |
| 4 | Extends (class or form inheritance, recorded at line 1) |
| 6 | Delegate declaration |
| 7 | Attribute usage (e.g. `[DataContractAttribute]`) |
| 9 | Tag / metadata label |
| 10 | Method override (source overrides target method) |

---

## Common Query Patterns

### Find all callers of a method

```sql
SELECT src.Path AS Caller, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Classes/MyClass/Methods/myMethod'
  AND r.Kind = 1
ORDER BY src.Path;
```

### Find all references to an object (any kind)

```sql
SELECT src.Path AS Source, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path LIKE '/Classes/MyClass%'
ORDER BY r.Kind, src.Path;
```

### Find all subclasses of a base class

```sql
SELECT src.Path AS Subclass
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Classes/BaseClass'
  AND r.Kind = 4
ORDER BY src.Path;
```

### Find all classes implementing an interface

```sql
SELECT src.Path AS Implementor
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Classes/IMyInterface'
  AND r.Kind = 3
ORDER BY src.Path;
```

### Find all overrides of a base method

```sql
SELECT src.Path AS Override, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Classes/BaseClass/Methods/myMethod'
  AND r.Kind = 10
ORDER BY src.Path;
```

### Find where a table is used

```sql
SELECT src.Path AS Source, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Tables/SalesTable'
ORDER BY r.Kind, src.Path;
```

### Find where a field is used

```sql
SELECT src.Path AS Source, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Tables/SalesTable/Fields/SalesId'
ORDER BY src.Path;
```

### Find what a method calls / references

```sql
SELECT tgt.Path AS Target, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE src.Path = '/Classes/MyClass/Methods/myMethod'
ORDER BY r.Kind, r.Line;
```

### Limit results to a specific module

Add a JOIN to Modules and filter by Module name:

```sql
SELECT src.Path AS Source, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
JOIN Modules m  ON m.Id  = src.ModuleId
WHERE tgt.Path = '/Tables/SalesTable'
  AND m.Module = '<YourModule>'
ORDER BY src.Path;
```

### Find all objects in a module

```sql
SELECT n.Path
FROM Names n
JOIN Modules m ON m.Id = n.ModuleId
WHERE m.Module = '<YourModule>'
  AND n.Path NOT LIKE '%/Methods/%'
  AND n.Path NOT LIKE '%/Fields/%'
  AND n.Path NOT LIKE '%/DataSources/%'
  AND n.Path NOT LIKE '%/EnumValues/%'
ORDER BY n.Path;
```

### Look up the module an object belongs to

```sql
SELECT n.Path, m.Module
FROM Names n
JOIN Modules m ON m.Id = n.ModuleId
WHERE n.Path LIKE '/Classes/MyClass%'
ORDER BY n.Path;
```

### List available modules

```sql
SELECT Id, Module FROM Modules ORDER BY Module;
```

---

## Running Queries

### Inline

```powershell
& $sqlcmd -S localhost -E -d DYNAMICSXREFDB -Q "<SQL>" -W
```

### Multi-line

```powershell
$sql = @"
SELECT src.Path, r.Kind, r.Line
FROM [References] r
JOIN Names src ON src.Id = r.SourceId
JOIN Names tgt ON tgt.Id = r.TargetId
WHERE tgt.Path = '/Classes/MyClass'
ORDER BY r.Kind, src.Path;
"@
$tmp = "$env:TEMP\xrefdb_$(Get-Date -Format 'yyyyMMddHHmmss').sql"
$sql | Out-File $tmp -Encoding UTF8 -Force
& $sqlcmd -S localhost -E -d DYNAMICSXREFDB -i $tmp -W
Remove-Item $tmp -Force -ErrorAction SilentlyContinue
```

**Useful flags:** `-W` trim trailing whitespace (default) · `-y 0` no column truncation — use instead of `-W` when output is cut off (`-W` and `-y`/`-Y` are mutually exclusive) · `-t <sec>` timeout

---

## Tips

- Paths are **case-sensitive** in `LIKE` patterns — match the casing in the DB (PascalCase for object names).
- Use `LIKE '/Classes/MyClass%'` to capture both the class declaration and all its methods/nested items.
- Use `LIKE '%MyClass%'` for a broad search when you're unsure of the full path prefix.
- Use `TOP N` liberally — the References table can be very large.
- The cross-reference data reflects the **last full build**. Objects added or modified since the last build may not appear.

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `FATAL: CHE not confirmed` | Run from a CHE/Tier-1 VM |
| `sqlcmd not found` | Install SQL Server client tools |
| `Incorrect syntax near 'References'` | Wrap in brackets: `[References]` |
| `-W` and `-y` conflict error | Remove `-W` to use `-y 0` (no truncation), or remove `-y 0` to keep `-W` (trim whitespace) |
| No rows returned | Try broader `LIKE '%ObjectName%'` pattern; check if last build indexed the object |
| Output truncated | Remove `-W` and add `-y 0` |

---

## Related Skills

| Skill | When to use instead |
|---|---|
| `d365-che-query-axdb` | Query live data in AxDB (records, batch jobs, company data) |
