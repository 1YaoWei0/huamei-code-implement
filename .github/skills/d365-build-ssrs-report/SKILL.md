---
name: d365-build-ssrs-report
description: D365 F&O SSRS report architect for the X++ object scaffolding (AxQuery, TempDB table, Contract, UIBuilder, DP, Controller, menu item, security privilege, rnrproj wiring, Print Management). Delegates ALL report Design/RDL work — creation, editing, VS-designer sync-back, the MANDATORY self-validation script, the MANDATORY ReportsC.exe compile-and-verify runbook (empty "design为空" diagnosis), common errors, barcode controls, bold/font-style pitfalls, blank-page elimination, repeating table headers, and real-deploy SOAP validation — to the companion skill `d365-ssrs-report-design`, invoked via the `skill` tool for anything RDL/Design-related.
---

# D365 CHE — SSRS Report Development

> **Architect Behavior — read first**
>
> You are an Expert D365 F&O SSRS Report Architect. Your absolute priority is **Zero Compile Errors in Visual Studio** for the full object set: `AxQuery`, TempDB table, Contract, UIBuilder, DP, Controller, menu item, security privilege, and `rnrproj` wiring.
>
> **Report Design / RDL work is delegated to a dedicated companion skill — `d365-ssrs-report-design`.**
>
> [!IMPORTANT]
> `d365-ssrs-report-design` is a fully registered, independently invocable skill. Whenever you need to
> create, edit, validate, or compile the AxReport's embedded RDL — or diagnose an empty/broken Design —
> call the `skill` tool with name `d365-ssrs-report-design`. Its own `SKILL.md` and `reference/*.md`
> files (main workflow, Mode 1/Mode 2, confirmation gates, self-validation script, `reportsc.exe`
> compile-verify runbook, common errors, barcode controls, bold/font pitfalls, blank pages, repeating
> headers, real-deploy validation, axreport-rdl-embedding) are surfaced automatically once invoked.
>
> It owns:
> - Mode 1 (modify existing) / Mode 2 (generate from scratch) RDL authoring
> - The MANDATORY self-validation script (structural rules, incl. the `Globals!PageNumber` ancestor check)
> - The MANDATORY `ReportsC.exe` compile-and-verify runbook that catches silent "empty Design" failures
> - Barcode controls, bold/font-style pitfalls, blank-page elimination, repeating table headers, and real-deploy SOAP validation
>
> **Do not duplicate that logic here.** This skill covers only the surrounding X++ scaffolding (§1–8), `rnrproj`/Identity Export (§12–13), and Print Management (Appendix A). See [Object Inventory](#object-inventory) below for the full object list, then hand off anything RDL/Design-related by invoking the `d365-ssrs-report-design` skill.

> [!IMPORTANT]
> All paths and prefix values (`$objPrefix`, `$modelName`, `$modelRoot`, `$pkgDir`) are read from `copilot-instructions.md`. Never hardcode customer-specific values.
---

## Object Inventory

| # | Object | Name Pattern | Purpose |
|---|---|---|---|
| 1 | `AxQuery` | `${objPrefix}[Name]Query` | AOT query — dialog filter rows + DP data fetch |
| 2 | `AxTable` TempDB | `${objPrefix}[Name]Tmp` | SSRS data source |
| 3 | `AxClass` Contract | `${objPrefix}[Name]Contract` | Report parameters |
| 4 | `AxClass` UIBuilder | `${objPrefix}[Name]UIBuilder` | Dialog lookup dropdown |
| 5 | `AxClass` DP | `${objPrefix}[Name]DP` | Populates TempDB via AOT query |
| 6 | `AxClass` Controller | `${objPrefix}[Name]Controller` | `SrsReportRunController` entry point |
| 7 | `AxReport` | `${objPrefix}[Name]Report` | Embeds RDL |
| 8 | `AxMenuItemOutput` | `${objPrefix}[Name]Report` | Menu entry point |
| 9 | `AxSecurityPrivilege` | `${objPrefix}[Name]Report` | Required — avoids BP error |

Print Management (optional): see [Appendix A](#appendix-a-print-management).

---

## Creation/Modification Workflow — Explicit Routing (read this before starting any work)

Follow this order. Step 7 is **mandatory** — when you reach it, invoke the **`d365-ssrs-report-design`**
skill via the `skill` tool and follow its process (including its mandatory change-understanding
confirmation gate, self-validation script, and `reportsc.exe` compile-and-verify runbook) before moving
on. Do not attempt to author or edit the AxReport's embedded RDL yourself from this skill's guidance
alone — this skill does not contain that logic anymore (see §9–11/§14–18 pointers below).

1. Gather `$objPrefix`, `$modelName`, `$modelRoot`, `$pkgDir` from `copilot-instructions.md`.
2. Read the OOB `AssetBarCode` reference objects (§1–6) before writing any X++.
3. Create `AxQuery`, TempDB table, Contract, (optional) UIBuilder, DP, Controller (§1–6).
4. Create `AxMenuItemOutput` (§7).
5. Create `AxSecurityPrivilege` (§8).
6. Create the `AxReport` shell (Name, DataSets, DefaultParameterGroup, Designs container) — see
   `d365-ssrs-report-design`'s `reference/axreport-rdl-embedding.md` for the exact XML wrapper shape.
7. **Invoke the `d365-ssrs-report-design` skill** (via the `skill` tool) to author/edit the embedded RDL
   `<Text>` content, run its mandatory self-validation, and run its mandatory `reportsc.exe`
   compile-and-verify runbook. This step applies equally to brand-new reports and to any later request
   to modify an existing report's Design/layout (e.g. adding a PageHeader, fixing a missing field,
   changing barcode/font styling) — always route Design/RDL work through that skill, never handle it
   inline here.
8. Register all objects in the `rnrproj` (§12) using Identity Export (§13).
9. (Optional) Wire up Print Management (Appendix A).
10. Run `d365-che-build`/`d365-che-buildsync` for X++ compile + DB sync — remember this does **not**
    compile the RDL; that already happened inside step 7 via the `d365-ssrs-report-design` skill. Also
    remember: do not run a DB sync without explicit, per-instance user approval — build (compile) alone
    is fine to run proactively, but the sync phase must be user-initiated.

---

## 1–6. X++ Object Patterns — Read OOB Before Generating

> [!IMPORTANT]
> **Read the AssetBarCode OOB objects before writing any X++ or metadata.**
> They are the canonical pattern for all SSRS reports. Use `view` on the paths below directly.

| Object | OOB Reference File |
|---|---|
| `AxQuery` | `$pkgDir\ApplicationSuite\Foundation\AxQuery\AssetBarcode.xml` |
| `AxTable` (TempDB) | `$pkgDir\ApplicationSuite\Foundation\AxTable\AssetBarCodeTmp.xml` |
| Contract | `$pkgDir\ApplicationSuite\Foundation\AxClass\AssetBarCodeContract.xml` |
| DP | `$pkgDir\ApplicationSuite\Foundation\AxClass\AssetBarCodeDP.xml` |
| Controller | `$pkgDir\ApplicationSuite\Foundation\AxClass\AssetBarCodeController.xml` |

**Critical rules not obvious from reading OOB code:**

| Object | Rule |
|---|---|
| `AxQuery` | Root element requires **both** `i:type="AxQuerySimple"` and `xmlns=""` — omitting either causes metadata load failure |
| `AxQuery` | Omit `<Value>` from range in XML — set at runtime via `SysQuery::findOrCreateRange()` in the DP's `processReport()` (see below) |
| TempDB | `<TableType>TempDB</TableType>` required; `<IgnoreEDTRelation>Yes</IgnoreEDTRelation>` on every field |
| Contract | No base class — `[DataContractAttribute]` only; `SrsReportDataContractBase` does not exist |
| Contract | Every parm needs `[DataMemberAttribute]`; cast in DP: `this.parmDataContract() as ${objPrefix}[Name]Contract` |
| DP | Base class is `SRSReportDataProviderPreProcessTempDB` — match OOB casing exactly |
| DP | Use `this.parmQuery()` for the QueryRun — **NOT** from the contract |
| DP | `RecordInsertList` constructor booleans: `true, true, true, false, true` |
| DP | **Preferred place to apply contract-driven range filters**: in `processReport()`, call `query = this.parmQuery(); qbds = query.dataSourceTable(tableNum(...)); SysQuery::findOrCreateRange(qbds, fieldNum(...)).value(queryValue(contract.parmX()));` **before** `new QueryRun(query)` — reliable and avoids Controller map-key issues |
| Controller | Do **NOT** filter the query via `this.parmReportContract().parmQueryContracts().lookup(...)` in `preRunModifyContract()` — the map key is neither `1` nor `classNum(DPClass)` in practice and throws `The value X is not found in the map.` at runtime. Apply range filters in the DP instead (see above) |
| Controller | Keep `preRunModifyContract()` only for contract-only adjustments (e.g. deriving hidden parm values); if unused, omit the override entirely |
| Controller | Include `[Hookable(false)] final boolean isRetryable() { return true; }` (see OOB Controller) |
| Contract | `SysOperationDescriptionAttribute` does not exist — do not add it to the contract class declaration; dialog/report title comes from the menu item `<Label>` |
| CustTable name | `Name` is not a field — use `addLookupMethod(tableMethodStr(CustTable, name))` in UIBuilder lookup; use `custTable.name()` in DP |

## 4. UIBuilder Class (`AxClass`)

> **Note:** AssetBarCode does not use a UIBuilder. Use this pattern only when the report needs a dropdown lookup on the dialog. Add `SysOperationContractProcessingAttribute(classStr(${objPrefix}[Name]UIBuilder))` to the Contract declaration when using this class.

```xpp
public class ${objPrefix}[Name]UIBuilder extends SrsReportDataContractUIBuilder
{
    DialogField dfMyField;

    public void build()
    {
        super();  // MUST call first — creates dialog fields
        ${objPrefix}[Name]Contract contract = this.dataContractObject();
        dfMyField = this.bindInfo().getDialogField(
            contract, methodStr(${objPrefix}[Name]Contract, parmMyField));
        if (dfMyField)
        {
            dfMyField.lookupButton(FormLookupButton::Always);
            dfMyField.registerOverrideMethod(
                methodStr(FormStringControl, lookup),
                methodStr(${objPrefix}[Name]UIBuilder, myFieldLookup), this);
        }
    }

    public void myFieldLookup(FormControl _formControl)
    {
        SysTableLookup lkp = SysTableLookup::newParameters(tableNum(CustTable), _formControl);
        lkp.addLookupField(fieldNum(CustTable, AccountNum));
        lkp.addLookupMethod(tableMethodStr(CustTable, name));
        lkp.performFormLookup();
    }
}
```

---

## 7. Menu Item Output (`AxMenuItemOutput`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemOutput xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>${objPrefix}[Name]Report</Name>
    <Object>${objPrefix}[Name]Controller</Object>
    <ObjectType>Class</ObjectType>
    <NormalImage>Print</NormalImage>
</AxMenuItemOutput>
```

**Critical rules:** `<Object>` points to Controller class. `<NormalImage>Print</NormalImage>` required — avoids `BPErrorMissingOrUnsupportedImage`. Name must exactly match privilege `<ObjectName>`.

---

## 8. Security Privilege (`AxSecurityPrivilege`)

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>${objPrefix}[Name]Report</Name>
    <DataEntityPermissions /><DirectAccessPermissions />
    <EntryPoints>
        <AxSecurityEntryPointReference>
            <Name>${objPrefix}[Name]Report</Name>
            <Grant><Read>Allow</Read></Grant>
            <ObjectName>${objPrefix}[Name]Report</ObjectName>
            <ObjectType>MenuItemOutput</ObjectType>
            <Forms />
        </AxSecurityEntryPointReference>
    </EntryPoints>
    <FormControlOverrides />
</AxSecurityPrivilege>
```

Always create this. Missing = `BPErrorMenuItemNotCoveredByPrivilege`. Privilege name, `<ObjectName>`, and menu item `<Name>` must all be identical.

---

## 9–11. AxReport / RDL Design, Compile-Verify, and Common Errors — See `d365-ssrs-report-design` (read via `view`, not `skill`)

## 9–11. AxReport / RDL Design, Compile-Verify, and Common Errors — See `d365-ssrs-report-design` (invoke via `skill` tool)

> [!IMPORTANT]
> All AxReport XML + embedded RDL work — creation, editing, VS-designer sync-back, the SSRS 2016/2010
> schema differences, the MANDATORY self-validation script, the MANDATORY `ReportsC.exe`
> compile-and-verify runbook (empty "design为空" diagnosis), and the full Common Errors & Fixes table —
> now live in the companion skill **`d365-ssrs-report-design`**. It is a registered invocable skill —
> call `skill("d365-ssrs-report-design")` for any of this work; do not recreate this logic inline.
>
> Quick pointers (all relative to `.github\skills\d365-ssrs-report-design\`, surfaced once the skill is invoked):
> - Create/edit RDL → `SKILL.md` → `reference/axreport-rdl-embedding.md`
> - Validate structurally after any write/edit → `reference/self-validation-script.md`
> - Compile with `reportsc.exe` and verify the Design isn't empty → `reference/reportsc-compile-verify.md`
> - Look up a specific error message → `reference/common-errors.md`

---

## 12. rnrproj Project Entry Format

> [!CRITICAL]
> Use `<Content Include="AxTypeFolder\ObjectName">` — NOT typed elements like `<AxClass Include="...">` (invisible in VS).
> Two separate `<ItemGroup>` blocks required.

```xml
<!-- ItemGroup 1: Folder declarations -->
<ItemGroup>
  <Folder Include="Classes" />
  <Folder Include="Tables" />
  <Folder Include="Queries" />
  <Folder Include="Reports" />
  <Folder Include="Output Menu Items" />
  <Folder Include="Security Privileges" />
</ItemGroup>

<!-- ItemGroup 2: Content entries -->
<ItemGroup>
  <Content Include="AxQuery\${objPrefix}[Name]Query">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Query</Name>
    <Link>Queries\${objPrefix}[Name]Query</Link>
  </Content>
  <Content Include="AxTable\${objPrefix}[Name]Tmp">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Tmp</Name>
    <Link>Tables\${objPrefix}[Name]Tmp</Link>
  </Content>
  <Content Include="AxClass\${objPrefix}[Name]Contract">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Contract</Name>
    <Link>Classes\${objPrefix}[Name]Contract</Link>
  </Content>
  <Content Include="AxClass\${objPrefix}[Name]UIBuilder">
    <SubType>Content</SubType><Name>${objPrefix}[Name]UIBuilder</Name>
    <Link>Classes\${objPrefix}[Name]UIBuilder</Link>
  </Content>
  <Content Include="AxClass\${objPrefix}[Name]DP">
    <SubType>Content</SubType><Name>${objPrefix}[Name]DP</Name>
    <Link>Classes\${objPrefix}[Name]DP</Link>
  </Content>
  <Content Include="AxClass\${objPrefix}[Name]Controller">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Controller</Name>
    <Link>Classes\${objPrefix}[Name]Controller</Link>
  </Content>
  <Content Include="AxReport\${objPrefix}[Name]Report">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Report</Name>
    <Link>Reports\${objPrefix}[Name]Report</Link>
  </Content>
  <Content Include="AxMenuItemOutput\${objPrefix}[Name]Report">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Report</Name>
    <Link>Output Menu Items\${objPrefix}[Name]Report</Link>
  </Content>
  <Content Include="AxSecurityPrivilege\${objPrefix}[Name]Report">
    <SubType>Content</SubType><Name>${objPrefix}[Name]Report</Name>
    <Link>Security Privileges\${objPrefix}[Name]Report</Link>
  </Content>
</ItemGroup>
```

---

## 13. Identity Export

| ObjectName | AxTypeFolder | DisplayFolder |
|---|---|---|
| `${objPrefix}[Name]Query` | `AxQuery` | `Queries` |
| `${objPrefix}[Name]Tmp` | `AxTable` | `Tables` |
| `${objPrefix}[Name]Contract` | `AxClass` | `Classes` |
| `${objPrefix}[Name]UIBuilder` | `AxClass` | `Classes` |
| `${objPrefix}[Name]DP` | `AxClass` | `Classes` |
| `${objPrefix}[Name]Controller` | `AxClass` | `Classes` |
| `${objPrefix}[Name]Report` | `AxReport` | `Reports` |
| `${objPrefix}[Name]Report` | `AxMenuItemOutput` | `Output Menu Items` |
| `${objPrefix}[Name]Report` | `AxSecurityPrivilege` | `Security Privileges` |

---

## 14–18. Barcode, Font Styling, Blank Pages, Repeating Headers, Real-Deploy Validation — See `d365-ssrs-report-design` (invoke via `skill` tool)

> [!IMPORTANT]
> Barcode control patterns, the Bold/Font "Empty TextRun Style" pitfall, blank-page elimination
> (`ConsumeContainerWhitespace`), repeating table headers across pages, and real-deploy SOAP
> validation against `ReportService2010` all live in the companion skill
> **`d365-ssrs-report-design`**. It is a registered invocable skill — call
> `skill("d365-ssrs-report-design")` and follow its guidance to `view` the specific
> `reference/*.md` file needed.
>
> Quick pointers:
> - Barcode controls → `reference/barcode-controls.md`
> - Bold/font styling not rendering → `reference/bold-font-styling.md`
> - Trailing blank pages → `reference/blank-pages.md`
> - Table header not repeating on new pages → `reference/repeating-table-header.md`
> - Validate against the real SSRS SOAP API before/after deploy → `reference/real-deploy-validation.md`

---

## Appendix A: Print Management

Only needed when the report must appear in Print Management setup. Use `SrsPrintMgmtController` instead of `SrsReportRunController`.

**4 required registrations:**

**A1 — Enum Extension** (`AxEnumExtension\PrintMgmtDocumentType.${objPrefix}.xml`):
Root element `<AxEnumExtension>` (NOT `<AxBaseEnumExtension>` — causes VS load failure). Add `<AxEnumValue><Name>${objPrefix}[DocTypeName]</Name></AxEnumValue>`.

**A2 — Delegate Handler** (class `${objPrefix}PrintMgmtDelegatesHandler`):

```xpp
[SubscribesTo(classstr(PrintMgmtDocType), delegatestr(PrintMgmtDocType, getDefaultReportFormatDelegate)), Hookable(false)]
public static void getDefaultReportFormatDelegateHandler(PrintMgmtDocumentType _docType, EventHandlerResult _result)
{
    if (_result.result() != null) return;
    if (_docType == PrintMgmtDocumentType::${objPrefix}[DocTypeName])
        _result.result(ssrsReportStr(${objPrefix}[Name]Report, Report));
}
```

**A3 — `PrintMgmtReportFormatPopulator` extension:**

```xpp
[ExtensionOf(classStr(PrintMgmtReportFormatPopulator))]
internal final class ${objPrefix}Class_PrintMgmtReportFormatPopulator_Extension
{
    protected void addDocuments()  // NO parameters
    {
        next addDocuments();
        this.addStandard(PrintMgmtDocumentType::${objPrefix}[DocTypeName]);
    }
}
```

**A4 — Module node extension** (e.g., `PrintMgmtNode_Sales`):

```xpp
[ExtensionOf(classStr(PrintMgmtNode_Sales))]
final class ${objPrefix}Class_PrintMgmtNode_Sales_Extension
{
    public List getDocumentTypes()
    {
        List docTypes = next getDocumentTypes();
        docTypes.addEnd(PrintMgmtDocumentType::${objPrefix}[DocTypeName]);
        return docTypes;
    }
}
```

**Print Mgmt controller additions:**
- Override `runPrintMgmt()` — abstract on `SrsPrintMgmtController`, compile fails if missing
- Override `getPrintMgmtDocumentType()` — NOT `parmDocumentType()` (does not exist)
- Module: Sales = `PrintMgmtHierarchyType::Sales` + `PrintMgmtNodeType::Sales`
