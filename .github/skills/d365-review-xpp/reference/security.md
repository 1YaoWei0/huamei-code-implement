# X++ Security — Code Review Checklist

Use this checklist to validate security patterns and role-based access control in D365 F&O code.

---

## Security Artifact Hierarchy

```
Role
 └── Duty
      └── Privilege
           └── Entry Point (Form, Report, Service, MenuItem)
```

### Rules to Enforce

- **Always build security bottom-up**: Entry Point → Privilege → Duty → Role.
- Flag security assignments that skip levels (e.g., Role → Privilege directly, bypassing Duty).
- Flag entry points without a corresponding privilege.

---

## Access Levels

| Level | Meaning |
|---|---|
| `NoAccess` | Hidden from user |
| `View` | Read-only |
| `Edit` | Read and write |
| `Create` | Add new records |
| `Delete` | Remove records |
| `Correct` | Time-correctable records |
| `Approve` | Workflow approval |
| `Full` | All permissions |

Flag overly permissive access levels (e.g., `Full` where `Edit` suffices).

---

## Authoring Security Objects (AOT)

Rules for PRs that add or change roles, duties, privileges, or entry-point permissions:

- **Entry points** are menu items, web content items, and service operations. Each entry point in a privilege carries its own permission grants (`Read`, `Update`, `Create`, `Correct`, `Delete`, `Invoke`) — review each grant against what the task actually needs.
- **Every new menu item / service operation ships with a privilege** — flag new entry points that no privilege references (the feature is unreachable except by admins, and access decisions get deferred to production).
- **Privileges group the permissions for one task; duties group privileges for a business-process step.** Assign **duties** to roles — although privileges *can* be attached to roles directly, Microsoft's guidance is to grant through duties for maintainability. Flag privilege-on-role shortcuts in new security design.
- **Don't modify Microsoft's standard roles/duties in place** — updates overwrite or fork them and modified-vs-standard becomes hard to audit. Duplicate the standard role (or extend via a new duty) instead. Flag direct edits to out-of-box security artifacts.
- Naming convention: privileges commonly end in `Maintain` (full CRUD for a task) or `View` (read-only), e.g., `FMRentalMaintain` / `FMRentalView` — follow the pattern used by surrounding artifacts.
- Data entities need **View/Maintain privileges** too — see `data-entities.md`.
- `AosAuthorization` (note casing — not `AOSAuthorization`) is a **field-level** metadata property (`Yes`/`No`), not a table-level enum of data-access operations **[corrected after verifying in AOT]**. It appears on individual `AxTableField` elements (e.g., `CustTable.BirthCountyCode_IT`, `BirthPlace_IT`) to mark fields whose access must be re-verified server-side (typically sensitive/localization fields), not on the table root. Check it on new fields holding sensitive data, and don't assume it exists as a table-wide switch.

---

## Programmatic Security Checks

### Correct Patterns

`SecurityRights` is an **instance** class — its check methods are not static. The menu item
check takes a `SecurableType` first and the menu item name second:

```xpp
// Check menu item access (SecurityRights is a kernel class with no AOT-browsable AxClass metadata,
// but the pattern below is confirmed via Microsoft's own EventSecurity.xml/AifUserSessionService.xml) [verified]
SecurityRights securityRights = SecurityRights::construct();

if (securityRights.hasMenuItemAccess(SecurableType::MenuItemDisplay, menuItemStr(FMRental)))
{
    // ...
}

// Retrieve the effective access right for a menu item
AccessRight right = securityRights.menuItemAccessRight(SecurableType::MenuItemDisplay, menuItemStr(FMRental));
```

An alternative for menu item checks is `MenuFunction`:

```xpp
if (new MenuFunction(menuItemStr(FMRental), MenuItemType::Display).hasRunPermissions())
```

### Rules to Enforce

- **Never hard-code user/role checks with `curUserId()` for authorization** — use the security framework. Flag patterns like `if (curUserId() == 'Admin')`.
- Flag static-style calls such as `SecurityRights::hasMenuItemAccess(menuItemStr(...), MenuItemType::...)` — the check methods are instance methods, and the first parameter is a `SecurableType`, not the menu item name.
- For field-level security checks, use `securityRights.fieldAccessRight(_tableName, _fieldName)` (returns `AccessRight`) — confirmed via Microsoft usage in `SysEPCustomFilter` and `AifUserSessionService` **[verified in AOT]**. The table-level equivalent is `securityRights.tableAccessRight(_tableName)`. Flag code that reimplements this check via raw `SecurityKey`/`AOSAuthorization` lookups instead of calling `SecurityRights`.
- Use compile-time functions (`menuItemStr`, `tableNum`, `fieldNum`) — flag hardcoded strings/IDs.

---

## Extensible Data Security (XDS) — Row-Level Security

XDS policies are **AOT metadata artifacts**, not classes. A policy consists of a policy
query plus a Security Policy element. Flag any code or guidance that implements XDS as an
X++ class (e.g., extending a policy base class or overriding `buildQuery()`) — no such API
exists.

### Policy Structure Rules

- **Policy query**: an AOT Query with the primary table as its data source and ranges that
  restrict which records are visible.
- **Security Policy element** properties to check:
  - `Primary Table` — the table whose records drive the filtering. Must have an explicit
    relation to each constrained table.
  - `Query` — the policy query above.
  - `Constrained Table = Yes` also secures access to the primary table itself.
  - `Operation` — `Select`, `Insert`, `Update`, `Delete`, `InsertUpdateDelete`, or `AllOperations`.
  - `Enabled` — flag policies deployed disabled without explanation.
- **Constrained tables** are the related tables secured through their relation to the
  primary table. Every constrained table needs a valid table relation.
- The policy query is added to the WHERE/ON clause of every SELECT/INSERT/UPDATE/DELETE
  against constrained tables — review policy queries for performance impact.

### Context Rules

- Policies apply based on **context**, which ties them to roles — not to duties or privileges:
  - `RoleName` — policy applies only to users assigned one specific role.
  - `RoleProperty` — used with `ContextString` to apply to multiple roles that share the
    same context string.
  - Application context — applies when the application sets a matching context string via
    the `XDS::setContext` API.
- Flag guidance or metadata that attaches an XDS policy to a duty or privilege.

### Key XDS Cautions

- When multiple policies apply, the **intersection** of records is accessible — a record
  must satisfy every applicable policy.
- **XDS is not supported for financial dimension data** — policies on backing entities
  (customers, vendors, operating units) can make dimension values appear blank or corrupt
  dimension data. Flag XDS policies on dimension backing tables/views (e.g., `DimAttribute*`).
- The `XDSDataAccessPolicyBypassRole` role bypasses all XDS policies — useful for
  diagnosing missing-data issues; flag it in any permanent role assignment.
- Test policies using **System administration > Security > Security diagnostics** and with
  a non-admin user.

---

## Key Security Best Practices

Flag violations of these practices:

1. **Never hard-code user/role checks** with `curUserId()` for authorization.
2. **Grant minimum necessary access** — prefer Duty-level grants over direct shortcuts.
3. **Always assign security to menu items**, not directly to forms or tables.
4. **Use Segregation of Duties (SoD) rules** to flag conflicting duty assignments.
5. **Test security with a non-admin user** — admin bypasses all security checks.
6. Flag any code that checks `isSystemAdministrator()` as a security gate — this bypasses the framework.
