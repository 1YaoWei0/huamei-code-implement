---
name: d365-che-query-axdb
description: >
  Queries or modifies the local D365 F&O AxDB database using sqlcmd with Windows Authentication.
  Use for record lookups, field value checks, row counts, data investigation, debugging unexpected
  values, or any direct SQL access against AxDB — even if the user does not mention SQL, sqlcmd,
  or AxDB by name.
---

# Query AxDB on localhost

Runs SQL against local **AxDB** via `sqlcmd` using Windows Authentication. **CHE only.**

---

## Step 0 — Environment & Tool Check (run first, every time)

```powershell
# CHE detection: AosService\PackagesLocalDirectory on any drive
$isCHE = [bool]((Get-PSDrive -PSProvider FileSystem).Root |
    Where-Object { Test-Path (Join-Path $_ 'AosService\PackagesLocalDirectory') } |
    Select-Object -First 1)

# UDE detection
$isUDE = Test-Path (Join-Path $env:LOCALAPPDATA 'Microsoft\Dynamics365')

if (-not $isCHE) {
    if ($isUDE) {
        throw "FATAL: Unified Development Environment (UDE) detected. " +
              "This skill is CHE-only. Connect to your UDE SQL instance manually with appropriate credentials."
    }
    throw "FATAL: CHE not confirmed (AosService\PackagesLocalDirectory not found on any drive). " +
          "This skill must not run against non-development databases. Aborting."
}
Write-Host "CHE confirmed." -ForegroundColor Green

# sqlcmd detection
$sqlcmd = Get-Command sqlcmd -ErrorAction SilentlyContinue |
          Select-Object -ExpandProperty Source
if (-not $sqlcmd) {
    $fallback = 'C:\Program Files\Microsoft SQL Server\Client SDK\ODBC\170\Tools\Binn\SQLCMD.EXE'
    if (Test-Path $fallback) {
        $sqlcmd = $fallback
        Write-Warning "sqlcmd not on PATH; using fallback: $sqlcmd"
    } else {
        Write-Error "sqlcmd not found. Install SQL Server client tools and re-run."
        exit 1
    }
}
Write-Host "sqlcmd: $sqlcmd" -ForegroundColor Green
```

Store `$sqlcmd` and reuse it in subsequent query steps.

---

## Query Patterns

### Inline query
```powershell
& $sqlcmd -S localhost -E -d AxDB -Q "<SQL>" -W
```

### Multi-line query
```powershell
$sql = @"
SELECT TOP 10 T.<KeyCol>, T.DATAAREAID
FROM <TableName> T
WHERE T.DATAAREAID = '<CompanyId>'
ORDER BY T.<KeyCol>;
"@
$tmp = "$env:TEMP\axdb_$(Get-Date -Format 'yyyyMMddHHmmss').sql"
$sql | Out-File $tmp -Encoding UTF8 -Force
& $sqlcmd -S localhost -E -d AxDB -i $tmp -W
Remove-Item $tmp -Force -ErrorAction SilentlyContinue
```

**Flags:** `-W` trim whitespace · `-y 0` no truncation · `-s ","` CSV · `-t <sec>` timeout

---

## D365FO Conventions

Filter by `DATAAREAID` for company-scoped tables. List companies: `SELECT ID, NAME FROM DATAAREA ORDER BY ID;`

System columns on most tables: `RECID`, `DATAAREAID`, `PARTITION`, `CREATEDDATETIME`, `MODIFIEDDATETIME`, `CREATEDBY`, `MODIFIEDBY`

---

## Common Queries

```sql
-- Preview columns
SELECT TOP 0 * FROM <TableName>;

-- List columns with types
SELECT COLUMN_NAME, DATA_TYPE, CHARACTER_MAXIMUM_LENGTH
FROM INFORMATION_SCHEMA.COLUMNS WHERE TABLE_NAME = '<TableName>' ORDER BY ORDINAL_POSITION;

-- Record count by company
SELECT DATAAREAID, COUNT(*) AS Cnt FROM <TableName> GROUP BY DATAAREAID ORDER BY Cnt DESC;

-- Lookup by RecId
SELECT * FROM <TableName> WHERE RECID = <recid>;

-- Find custom extension fields (replace prefix as needed)
SELECT COLUMN_NAME, DATA_TYPE FROM INFORMATION_SCHEMA.COLUMNS
WHERE TABLE_NAME = '<TableName>' AND COLUMN_NAME LIKE '<Prefix>%' ORDER BY COLUMN_NAME;

-- Recent batch jobs
SELECT TOP 20 CAPTION, STATUS, STARTDATETIME, ENDDATETIME, DATAAREAID
FROM BATCHJOB ORDER BY STARTDATETIME DESC;
```

---

## Non-SELECT Approval (required before execution)

Before executing any SQL that is **not** a pure read (`SELECT` / `WITH … SELECT` / read-only
`EXEC sp_help*`), you **must** use the `ask_user` tool to obtain explicit user approval.

**Classification quick-reference:**

| Statement type | Requires approval? |
|---|---|
| `SELECT`, `WITH` (CTE → SELECT), `EXEC sp_help*` / `sp_columns` / `sp_tables` | No |
| `INSERT`, `UPDATE`, `DELETE`, `MERGE`, `TRUNCATE` | **Yes** |
| `CREATE`, `ALTER`, `DROP` | **Yes** |
| Any other `EXEC` / `EXECUTE` | **Yes** |

**Approval prompt** — use `ask_user` with:
- `question`: `"The following SQL modifies data or schema. Approve execution against AxDB on localhost?\n\n<paste SQL here>"`
- `choices`: `["Yes, execute it", "No, cancel"]`

If the user selects **"No, cancel"** or any non-approval response, **stop** — do not execute the SQL.

---

## DML (always use a transaction)

```powershell
$sql = @"
BEGIN TRANSACTION;
UPDATE <TableName> SET <Col> = '<Val>' WHERE <KeyCol> = '<Key>' AND DATAAREAID = '<Co>';
SELECT @@ROWCOUNT AS RowsAffected;
ROLLBACK TRANSACTION; -- change to COMMIT when satisfied
"@
```

---

## Other Databases

| Database | Purpose | `-d` value |
|---|---|---|
| `AxDB` | Main operational | `-d AxDB` |

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| `FATAL: … UDE detected` at Step 0 | This skill is CHE-only — run it from a CHE/Tier-1 VM |
| `FATAL: CHE not confirmed` at Step 0 | `AosService\PackagesLocalDirectory` not found — verify environment |
| sqlcmd not found | Install SQL Server client tools or verify fallback path |
| `Login failed` | Grant current Windows user `sysadmin` or `db_datareader` |
| `Cannot open database "AxDB"` | Run `SELECT name, state_desc FROM sys.databases` to check |
| Output truncated | Add `-y 0` (and optionally `-Y 0` for wide fixed-length types) to prevent truncation; you can keep `-W`. |
| Query times out | Add `-t 300` |

---

## Related Skills

| Skill | When to use instead |
|---|---|
| `refresh-axdb` | Replace the entire AxDB with a .bacpac restore |
