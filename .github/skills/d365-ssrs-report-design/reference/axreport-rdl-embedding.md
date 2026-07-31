# AxReport XML + RDL Embedding

### Write Rules (CRITICAL)

| Rule | Reason |
|---|---|
| **Always use Node.js for initial creation** | PowerShell here-strings timeout on large files → corrupt partial write |
| **Never use `$xml.Save()`** | Re-encodes `&amp;` → `&amp;amp;` double-encoding |
| **Never use `[System.Text.Encoding]::UTF8`** | Writes BOM (EF BB BF) → breaks XML parse |
| **Encode `&` FIRST, then `<`, `>`** | `&amp;` in RDL (VB concat) → `&amp;amp;` in AxReport XML → SSRS decodes to `&amp;` at runtime ✓ |
| **`rd:DataSourceID` and `rd:ReportID` must be valid GUIDs** | Plain strings cause `Guid should contain 32 digits` error |
| **No `<DisableIndividualTransformation />`** in `<AxReportDesign>` | Causes ReportsC to produce empty `<Body>` |
| **NEVER use `[System.Text.RegularExpressions.Regex]::Escape()` to build a replacement/insert string** | `Regex.Escape()` is for *match patterns*, not *replacement content*. It converts real CR/LF bytes (`\r`=char 13, `\n`=char 10) into the literal 2-character text `\r`/`\n`. If a later "unescape" step (e.g. `-replace '\\(.)','$1'`) then strips the backslash, every real newline in the RDL is destroyed and replaced with the bare letters `r`/`n`. The XML stays well-formed (parses fine), but `ReportsC.exe` silently fails to deserialize it and falls back to an empty `<Body>` — with exit code 0 and no error/warning anywhere. **Always rebuild embedded `<Text>` content with plain substring slicing (`$str.Substring(0,$i) + ... `) or `.Replace()` — never Regex.Escape.** |
| **`<PageFooter>` inside `<Page>`** | `ReportSection → Page → PageFooter` — NOT direct child of ReportSection or Report |
| **`Globals!PageNumber` / `Globals!TotalPages` only inside `<PageHeader>`/`<PageFooter>`** | These global variables are illegal in any `Body` Textbox (including inside a Tablix header row/Rectangle). This passes XML well-formedness AND `reportsc.exe` compile with exit 0 — it only fails at real deploy with `SoapException: ... can be used only in the page header and page footer`. Root cause seen in practice: a "Page N" Textbox was copy-pasted into the Body's title/header Rectangle alongside company name/date fields, instead of being placed in the report's `PageFooter` (which already had its own correct "Page X of Y" textbox). Fix: delete/relocate the Body-level copy; keep exactly one Page-number control, and only inside `PageHeader`/`PageFooter`. **This check is now baked into the MANDATORY SELF-VALIDATION script (Rule 9) — it will fail fast before you ever attempt a deploy.** |
| **DataSources/DataSets/ReportParameters go AFTER `</ReportSections>`** | VS 2022 designer always appends them after ReportSections — match this order to avoid round-trip corruption |
| **`DataProvider` = `AXREPORTDATAPROVIDER`** | Not `AX_RDP` — use the exact string VS generates; add `<Transaction>true</Transaction>` and `<IntegratedSecurity>true</IntegratedSecurity>` |
| **DataSet `<Query>` needs explicit `<QueryParameters>`** | Each of the 6 AX params + DynamicParameter must be wired as `<QueryParameter Name="X"><Value>=Parameters!X.Value</Value></QueryParameter>` |
| **`<CodeModules>` required** | Include both D365 reporting assemblies or custom VB expressions fail at runtime |
| **`<CustomProperties>` for DynamicParameter** | `<Name>DynamicParameterAOTQueryName_{DP}_DynamicParameter</Name><Value>{AOTQueryName}</Value>` — wires AOT query to the parameter |
| **Grouped Tablix: every header row needs its own leaf member** | A group container with N static header rows needs N static leaf TablixMembers inside it (one per row), THEN a `<Group Name="DetailGroup" />` leaf for detail |
| **Grouped Tablix: detail `<TablixMember>` MUST have `<Group Name="DetailGroup" />`** | Inside an explicit row group, a `<TablixMember />` with **no** `<Group>` element is treated as **static** (renders once per group). The innermost repeating member **always** needs `<Group Name="DetailGroup" />`. Without it, only the first row per customer/group appears. |
| **All static leaf TablixMembers must share same `RepeatOnNewPage`** | SSRS enforces that all static members adjacent to a dynamic member have identical `RepeatOnNewPage` — set it consistently on ALL static leaves (true/true or false/false) |
| **Never absolute-position a column-header row and its data row inside ONE shared Rectangle/TablixCell** | Stacking "Item number/Item name/..." labels (Top=0in) and the bound data values (Top=0.2in) as loose sibling Textboxes inside a single Rectangle is not a real Tablix row structure — it compiles and deploys fine for a single record, but breaks (header repeats per record, or can't be marked to repeat per page) the moment more than one record needs to share a page. **Always model the header and the detail as two separate `TablixRow`/`TablixMember` pairs** — a static header row (see `repeating-table-header.md`) and a `Group Name="DetailGroup"` row — even for a report that currently shows one record per page. |
| **Referencing a D365 label (`@Module:LabelId`) inside an RDL `<Value>` requires the `=Labels!` prefix** | `<Value>@AlexCopilot:MyLabel</Value>` (no `=Labels!`) is NOT a valid RDL expression — SSRS renders it as literal static text (`@AlexCopilot:MyLabel` shows up verbatim on the report) instead of resolving the label. The correct source syntax is `<Value>=Labels!@AlexCopilot:MyLabel</Value>` (matches the `@Module:LabelId` format used everywhere else in this model's AOT XML — `<Label>`, `<Caption>`, etc. — just with the `=Labels!` expression prefix added). **Do NOT manually wrap it in quotes in the source** (e.g. `<Value>="Labels!@AlexCopilot:MyLabel"</Value>`) — `reportsc.exe` itself detects the bare `Labels!@Module:Id` token and wraps it in quotes during compilation. If the source is pre-quoted, `reportsc.exe` wraps it AGAIN, producing a double-quoted result (`=""Labels!@AlexCopilot:MyLabel""`) that compiles fine (exit 0) but fails real SSRS deploy with `SoapException: ... contains a colon or a line terminator` (the doubled quotes break the string boundary, leaving the colon inside `@Module:LabelId` outside any string literal). Verified against OOB **source** AxReport XML (e.g. `AdvancedQualityManagement\AdvancedQualityManagement\AxReport\QMSAQLInspectionReport.xml`, which contains the unquoted `<Value>=Labels!@SYS113617</Value>`) — the source must NEVER contain a quote character next to `Labels!`. After `reportsc.exe` compiles the correct (unquoted) source, the correct output looks like `="Labels!@AlexCopilot:MyLabel"` (exactly ONE pair of quotes) — verify against a known-good OOB **compiled** report (e.g. any `AxReport\*.rdl` under `AdvancedQualityManagement\Reports\` containing `Labels!@QMS:...`) if unsure whether a given compiled form is correct. |
| **One field = one real `TablixColumn`, never absolute `Left` offsets inside a single shared column** | A Body Tablix with only ONE `<TablixColumn>` (spanning the full table width) whose header/detail Textboxes are laid out side-by-side purely via different `Left` values on sibling Textboxes inside one `Rectangle`/`TablixCell` **looks** like a multi-column table but is architecturally a single column with absolute-positioned children. It renders correctly by accident, but breaks the SSRS column model (no real per-column resize, no column grouping, fragile alignment). **Always declare one `<TablixColumn>` per field** (`<TablixColumns>` has N entries matching N fields, widths summing to the table width) and put each header label / each data Textbox in its OWN `<TablixCell>` at `Left=0` (no `Left` needed — the column itself provides the offset). `<TablixColumnHierarchy>` must then have exactly N `<TablixMember />` entries (one per column), matching the OOB pattern used by e.g. `QMSDispensingTicket.Report.rdl`. |
| **A per-record field that spans the full table width (e.g. a barcode, or any single field wider than one column) is a NEW `TablixRow` in the SAME detail group, merged via `<ColSpan>`, NOT another sibling Textbox stacked inside one of the field cells** | This is a general pattern applicable to ANY report where a field must occupy the entire row width instead of a single column — the specific field doesn't matter. It must be its own `TablixRow` (with its own `<TablixCells>` — the first cell holds the Textbox + `<ColSpan>N</ColSpan>` where N = total column count, followed by N-1 empty self-closing `<TablixCell />` placeholders for the spanned columns), and its leaf `<TablixMember />` must be nested as an **additional sibling** under the SAME detail `<Group>` parent member (not a new top-level group) — see `<TablixMembers><TablixMember/><TablixMember/><TablixMember/></TablixMembers>` under the group in `QMSInventTestCorrectionV2.Report.rdl` (line ~6510) for the confirmed-working OOB pattern. This way the full-width row repeats exactly once per record, right after that record's field-value row, without introducing a second independent grouping level. |
| **A visually "long" Textbox that concatenates multiple fields with `&`/`+` and manual literal-space padding for alignment (e.g. `="Label A: " & FieldA & "   Label B: " & FieldB & "   Label C: " & FieldC`) must be split into one Textbox PER label and PER field, not left as a single multi-expression control** | Concatenating several fields into one Textbox with hand-tuned spaces/tabs to fake column alignment (commonly seen in a `PageHeader`/`PageFooter` "info line" like a Purchase-order/Warehouse/Orderer summary) is fragile: the alignment only happens to look right for one specific data length, breaks the moment any field's rendered text is longer/shorter than assumed, and cannot be independently resized, restyled, or reflowed. **Always split each `Label:` + `Value` pair into its own pair of Textboxes** (a static label Textbox with plain text, and a separate data-bound Textbox with `=First(Fields!X.Value, "DataSetName")` or `=Fields!X.Value`), each with an explicit `Left`/`Width` that reflects the real document layout — never simulate column spacing with literal spaces inside a single expression. This applies generally, to any report, not to any one project's specific fields (e.g. purchase order / warehouse / orderer info lines are just one example). See `common-errors.md` for the concrete before/after example. |
| **NEVER splice a `reportsc.exe`-COMPILED `.rdl` file back into the AxReport `<Text>` as if it were new SOURCE without first normalizing any `Labels!` expressions back to their unquoted form** | The compiled `.rdl` output already has `reportsc.exe`'s own quote-wrapping applied to every `=Labels!@Module:Id` expression (producing `="Labels!@Module:Id"`, one pair of quotes). If you then edit that `.rdl` file directly (e.g. to add/reposition controls) and copy its entire content back into AxReport XML's `<Text>` as the "new source" for the next compile — which is the normal workflow for surgical `.rdl`-level edits — `reportsc.exe` will detect the SAME `Labels!@Module:Id` token again on the NEXT compile and wrap it in ANOTHER layer of quotes, silently regressing back into the double-quote bug (`=""Labels!@Module:Id""`) described above, even though nothing about the label control itself was touched in this edit round. This regression is invisible in the edited `.rdl` diff (the label control is untouched) and only surfaces as a SOAP deploy failure on the NEXT compile-and-deploy cycle. **Before every re-embed (splice `.rdl` content into AxReport `<Text>`), run a normalization pass**: `$rdlContent = $rdlContent -replace '="Labels!(@[^"]+)"', '=Labels!$1'` to strip any already-applied quote-wrapping back to bare form, THEN encode/splice. Verify post-recompile with Rule 13 of `self-validation-script.md` (expects exactly ONE pair of quotes per `Labels!` expression in the compiled output) every time, not just after label-specific edits. |
| **No control's right edge (`Left + Width`) may exceed the printable page width** | The printable width = `Page InteractiveWidth`/`PageWidth` minus `LeftMargin` minus `RightMargin` (e.g. an 8.5in-wide page with 0.5in margins on each side gives a 7.5in printable width — this is the OOB convention, matching `LeftMargin`/`RightMargin` = 0.5in seen across `AdvancedQualityManagement\Reports\*.rdl`). A control (or the sum of controls sharing a row, e.g. several Label+Value pairs after splitting a long concatenated Textbox per the rule above) whose right edge extends past this width is NOT caught by XML well-formedness or by `reportsc.exe`'s compile (exit 0) — it silently causes SSRS to push the overflow onto an extra physical page per print row when the report is actually printed/exported to PDF/Word, which is easy to miss because an HTML preview does not always visually flag it. **Fix by shrinking other controls sharing that row/width so the total fits — never by letting a control's right edge exceed the printable width.** This check applies uniformly to `Body` Tablix columns, `PageHeader`/`PageFooter` Textboxes, and any `Rectangle`. Rule 15 of `self-validation-script.md` computes the printable width from `<Page>` and flags any control that exceeds it — run it after every layout change (not just after adding fields), since resizing/splitting existing controls can just as easily push the total width over the edge. |

### SSRS 2016 Schema (mandatory changes from 2008)

| Element | Old (2008) — breaks designer | Correct (2016) |
|---|---|---|
| Body | `<Report><Body>` | `<Report><ReportSections><ReportSection><Body>...<Width>...<Page>` |
| Textbox value | `<Textbox><Value>=expr` | `<Textbox><Paragraphs><Paragraph><TextRuns><TextRun><Value>=expr` |
| Border (all sides) | `<BorderStyle><Default>Solid</Default></BorderStyle>` | `<Border><Style>Solid</Style></Border>` — `<BorderStyle>` is **not a valid child of `<Style>`** in SSRS 2016; use `<Border>` |
| Border (one side) | `<BorderStyle><Bottom>Solid</Bottom></BorderStyle>` | `<BottomBorder><Style>Solid</Style></BottomBorder>` (similarly `TopBorder`, `LeftBorder`, `RightBorder`) |
| ColSpan | sibling of `</CellContents>` | `<CellContents>` child, positioned AFTER `</Textbox>` closes — i.e. `<CellContents><Textbox>...</Textbox><ColSpan>N</ColSpan></CellContents>`. **NEVER nest `<ColSpan>` inside `<Textbox>` itself** — that passes XML well-formedness but fails `reportsc.exe` with `Deserialization failed: The element 'Textbox' ... has invalid child element 'ColSpan' ...`. See Rule 16 in `self-validation-script.md` / `scripts/Test-RdlStructure.ps1`. |

**Grouped Tablix:** No ColSpan. Use uniform cell count across ALL rows (group header, col header, detail). Mixed counts = `Index out of range` in VS designer.

### Node.js Creation Script

```javascript
const fs     = require('fs');
const crypto = require('crypto');

// Read paths from $modelRoot / $modelName in copilot-instructions.md — NEVER hardcode a customer model name
const modelRoot = '<PackagesLocalDirectory>\\<ModelModule>\\<ModelDisplayName>';
const rdlOut    = modelRoot + '\\..\\Reports\\[Name]Report.Report.rdl';
const axOut     = modelRoot + '\\AxReport\\[Name]Report.xml';

const dsGuid  = crypto.randomUUID();
const rptGuid = crypto.randomUUID();

// RDL: write &amp; for VB & operator — it is already the correct form in RDL XML
// IMPORTANT: DataSources, DataSets, ReportParameters go AFTER </ReportSections> (VS 2022 layout)
const rdl = `<?xml version="1.0" encoding="utf-8"?>
<Report xmlns="http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition"
        xmlns:rd="http://schemas.microsoft.com/SQLServer/reporting/reportdesigner">
  <ReportSections>
    <ReportSection>
      <Body>
        <Height>2in</Height>
        <ReportItems><!-- Tablix goes here --></ReportItems>
      </Body>
      <Width>7.5in</Width>
      <Page>
        <PageHeight>11in</PageHeight><PageWidth>8.5in</PageWidth>
        <LeftMargin>0.5in</LeftMargin><RightMargin>0.5in</RightMargin>
        <TopMargin>0.5in</TopMargin><BottomMargin>0.5in</BottomMargin>
        <Style />
        <PageFooter>
          <Height>0.3in</Height>
          <PrintOnFirstPage>true</PrintOnFirstPage><PrintOnLastPage>true</PrintOnLastPage>
          <ReportItems>
            <Textbox Name="PageNumber">
              <Left>0in</Left><Top>0.05in</Top><Width>7.5in</Width><Height>0.2in</Height>
              <Style><TextAlign>Right</TextAlign><FontSize>8pt</FontSize><PaddingRight>4pt</PaddingRight></Style>
              <Paragraphs><Paragraph><TextRuns><TextRun>
                <Value>="Page " &amp; Globals!PageNumber &amp; " of " &amp; Globals!TotalPages</Value>
                <Style />
              </TextRun></TextRuns><Style /></Paragraph></Paragraphs>
            </Textbox>
          </ReportItems>
        </PageFooter>
      </Page>
    </ReportSection>
  </ReportSections>
  <rd:ReportID>` + rptGuid + `</rd:ReportID>
  <rd:ReportUnitType>Inch</rd:ReportUnitType>
  <DataSources>
    <DataSource Name="AutoGen__ReportDataProvider">
      <Transaction>true</Transaction>
      <ConnectionProperties>
        <DataProvider>AXREPORTDATAPROVIDER</DataProvider>
        <ConnectString />
        <IntegratedSecurity>true</IntegratedSecurity>
      </ConnectionProperties>
      <rd:DataSourceID>` + dsGuid + `</rd:DataSourceID>
    </DataSource>
  </DataSources>
  <DataSets>
    <DataSet Name="${objPrefix}[Name]Tmp">
      <Fields>
        <Field Name="FieldName"><DataField>${objPrefix}[Name]Tmp.1.FieldName</DataField><rd:TypeName>System.String</rd:TypeName></Field>
      </Fields>
      <Query>
        <QueryParameters>
          <QueryParameter Name="AX_PartitionKey"><Value>=Parameters!AX_PartitionKey.Value</Value></QueryParameter>
          <QueryParameter Name="AX_CompanyName"><Value>=Parameters!AX_CompanyName.Value</Value></QueryParameter>
          <QueryParameter Name="AX_UserContext"><Value>=Parameters!AX_UserContext.Value</Value></QueryParameter>
          <QueryParameter Name="AX_RenderingCulture"><Value>=Parameters!AX_RenderingCulture.Value</Value></QueryParameter>
          <QueryParameter Name="AX_ReportContext"><Value>=Parameters!AX_ReportContext.Value</Value></QueryParameter>
          <QueryParameter Name="AX_RdpPreProcessedId"><Value>=Parameters!AX_RdpPreProcessedId.Value</Value></QueryParameter>
          <QueryParameter Name="${objPrefix}[Name]DP_DynamicParameter"><Value>=Parameters!${objPrefix}[Name]DP_DynamicParameter.Value</Value></QueryParameter>
        </QueryParameters>
        <DataSourceName>AutoGen__ReportDataProvider</DataSourceName>
        <CommandType>Text</CommandType>
        <CommandText>SELECT * FROM ${objPrefix}[Name]DP.${objPrefix}[Name]Tmp</CommandText>
        <rd:UseGenericDesigner>true</rd:UseGenericDesigner>
      </Query>
    </DataSet>
  </DataSets>
  <ReportParameters>
    <ReportParameter Name="AX_PartitionKey">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_PartitionKey</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="AX_CompanyName">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_CompanyName</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="AX_UserContext">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_UserContext</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="AX_RenderingCulture">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_RenderingCulture</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="AX_ReportContext">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_ReportContext</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="AX_RdpPreProcessedId">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>AX_RdpPreProcessedId</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
    <ReportParameter Name="${objPrefix}[Name]DP_DynamicParameter">
      <DataType>String</DataType><Nullable>true</Nullable><Hidden>true</Hidden>
      <AllowBlank>true</AllowBlank><Prompt>${objPrefix}[Name]DP_DynamicParameter</Prompt><MultiValue>false</MultiValue>
    </ReportParameter>
  </ReportParameters>
  <CodeModules>
    <CodeModule>Microsoft.Dynamics.Framework.Reports, Version=7.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35</CodeModule>
    <CodeModule>Microsoft.Dynamics.ApplicationSuite.Reporting.BusinessLogic, Version=7.0.0.0, Culture=neutral, PublicKeyToken=31bf3856ad364e35</CodeModule>
  </CodeModules>
  <CustomProperties>
    <CustomProperty>
      <Name>DynamicParameterAOTQueryName_${objPrefix}[Name]DP_DynamicParameter</Name>
      <Value>${objPrefix}[Name]Query</Value>
    </CustomProperty>
  </CustomProperties>
</Report>`;

// Encode: & FIRST, then < and >
const enc = rdl.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

const axNames = ['AX_PartitionKey','AX_CompanyName','AX_UserContext',
  'AX_RenderingCulture','AX_ReportContext','AX_RdpPreProcessedId'];
// DynamicParameter name = {DPClassName}_DynamicParameter (NOT REPORTNAME_DynamicParameter)
const dpParam = '${objPrefix}[Name]DP_DynamicParameter';

const dsParams = axNames.map(n =>
  '<AxReportDataSetParameter><Name>'+n+'</Name><Alias>'+n+'</Alias><DataType>System.String</DataType><Parameter>'+n+'</Parameter></AxReportDataSetParameter>'
).join('') +
  '<AxReportDataSetParameter><Name>'+dpParam+'</Name><Alias>'+dpParam+'</Alias><DataType>Microsoft.Dynamics.AX.Framework.Services.Client.QueryMetadata</DataType><Parameter>'+dpParam+'</Parameter></AxReportDataSetParameter>';

const dgParams = axNames.map(n =>
  '<AxReportParameterBase xmlns="" i:type="AxReportParameter"><Name>'+n+'</Name><AllowBlank>true</AllowBlank><Nullable>true</Nullable><UserVisibility>Hidden</UserVisibility><DefaultValue /><Values /></AxReportParameterBase>'
).join('') +
  '<AxReportParameterBase xmlns="" i:type="AxReportParameter"><Name>'+dpParam+'</Name><AOTQuery>${objPrefix}[Name]Query</AOTQuery><AllowBlank>true</AllowBlank><DataType>Microsoft.Dynamics.AX.Framework.Services.Client.QueryMetadata</DataType><Nullable>true</Nullable><UserVisibility>Hidden</UserVisibility><DefaultValue /><Values /></AxReportParameterBase>';

const axXml = '<?xml version="1.0" encoding="utf-8"?>\n' +
'<AxReport xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns="Microsoft.Dynamics.AX.Metadata.V2">\n' +
'\t<Name>${objPrefix}[Name]Report</Name>\n' +
'\t<DataMethods />\n' +
'\t<DataSets>\n' +
'\t\t<AxReportDataSet xmlns="">\n' +
'\t\t\t<Name>${objPrefix}[Name]Tmp</Name>\n' +
'\t\t\t<DataSourceType>ReportDataProvider</DataSourceType>\n' +
'\t\t\t<Query>SELECT * FROM ${objPrefix}[Name]DP.${objPrefix}[Name]Tmp</Query>\n' +
'\t\t\t<FieldGroups />\n' +
'\t\t\t<Fields>\n' +
'\t\t\t\t<!-- One <AxReportDataSetField> per TempDB field — Alias = TableName.1.FieldName format -->\n' +
'\t\t\t\t<AxReportDataSetField><Name>FieldName</Name><Alias>${objPrefix}[Name]Tmp.1.FieldName</Alias></AxReportDataSetField>\n' +
'\t\t\t</Fields>\n' +
'\t\t\t<Parameters>' + dsParams + '</Parameters>\n' +
'\t\t</AxReportDataSet>\n' +
'\t</DataSets>\n' +
'\t<DefaultParameterGroup>\n' +
'\t\t<Name xmlns="">Parameters</Name>\n' +
'\t\t<ReportParameterBases xmlns="">' + dgParams + '</ReportParameterBases>\n' +
'\t</DefaultParameterGroup>\n' +
'\t<Designs>\n' +
'\t\t<AxReportDesign xmlns="" i:type="AxReportPrecisionDesign">\n' +
'\t\t\t<Name>Report</Name>\n' +
'\t\t\t<Text>' + enc + '</Text>\n' +
'\t\t</AxReportDesign>\n' +
'\t</Designs>\n' +
'\t<EmbeddedImages />\n' +
'</AxReport>';

fs.writeFileSync(rdlOut, rdl,   { encoding: 'utf8' });
fs.writeFileSync(axOut,  axXml, { encoding: 'utf8' });

// ── Self-validation: BOM + encoding checks (Node.js) ─────────────────────────
const rawBytes = fs.readFileSync(axOut);
const hasBom   = rawBytes[0]===0xEF && rawBytes[1]===0xBB && rawBytes[2]===0xBF;
const rawStr   = rawBytes.toString('utf8');
const tLen     = rawStr.indexOf('</Text>') - rawStr.indexOf('<Text>') - 6;
const dblEnc   = rawStr.indexOf('&amp;amp;') > 0;   // VB & correctly double-encoded
console.log('BOM:         ', hasBom  ? 'YES ✗' : 'NO ✓');
console.log('<Text> len:  ', tLen,   tLen > 500 ? '✓' : '✗ (suspiciously short)');
console.log('& re-encoded:', dblEnc  ? '✓' : '✗ (check VB concat in PageFooter)');
if (hasBom || tLen <= 500) { console.error('Node check FAILED'); process.exit(1); }

// ── Self-validation: structural RDL checks (Python) ──────────────────────────
// MANDATORY — catches SSRS deserialization errors that XML parse alone misses
const { execSync } = require('child_process');
const pyScript = `
import xml.etree.ElementTree as ET, sys
rdl   = open(r'${rdlOut.replace(/\\/g,'\\\\')}'.encode('utf-8').decode(), encoding='utf-8').read()
ns    = 'http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition'
issues = []
try:    root = ET.fromstring(rdl)
except ET.ParseError as e: print('FATAL PARSE:', e); sys.exit(1)
def tag(n): return '{%s}%s' % (ns, n)
for tm in root.iter(tag('TablixMembers')):
    if len(list(tm)) == 0:
        issues.append('Empty TablixMembers container (leaf member must omit TablixMembers, not use empty tag)')
def count_leaves(m):
    inner = m.find(tag('TablixMembers'))
    if inner is None: return 1
    return sum(count_leaves(c) for c in inner if c.tag == tag('TablixMember'))
for tablix in root.iter(tag('Tablix')):
    body = tablix.find(tag('TablixBody'))
    rows = len(list(body.find(tag('TablixRows')))) if body is not None else 0
    rh   = tablix.find(tag('TablixRowHierarchy'))
    outer = rh.find(tag('TablixMembers')) if rh else None
    leaves = sum(count_leaves(m) for m in outer if m.tag == tag('TablixMember')) if outer else 0
    if rows != leaves: issues.append('Tablix [%s]: rows=%d leaves=%d mismatch' % (tablix.get('Name','?'), rows, leaves))
for tb in root.iter(tag('Textbox')):
    if tb.find(tag('Paragraphs')) is None: issues.append('Textbox [%s] missing Paragraphs' % tb.get('Name'))
for rs in root.iter(tag('ReportSection')):
    page = rs.find(tag('Page'))
    if page is None or page.find(tag('PageFooter')) is None: issues.append('PageFooter not inside Page')
names = [tb.get('Name') for tb in root.iter(tag('Textbox'))]
dupes = set(n for n in names if names.count(n)>1)
if dupes: issues.append('Duplicate Textbox names: '+str(dupes))
for g in root.iter(tag('Group')):
    if g.get('Name') is None: issues.append('<Group> missing Name attribute — use <Group Name="...">')
for tm in root.iter(tag('TablixMember')):
    if tm.find(tag('PageBreak')) is not None: issues.append('<PageBreak> is direct child of TablixMember — move inside <Group>')
parent_map = {c: p for p in root.iter() for c in p}
def ancestor_tags(el):
    tags, cur = [], el
    while cur in parent_map:
        cur = parent_map[cur]; tags.append(cur.tag)
    return tags
for tb in root.iter(tag('Textbox')):
    for val in tb.iter(tag('Value')):
        expr = val.text or ''
        if 'Globals!PageNumber' in expr or 'Globals!TotalPages' in expr:
            anc = ancestor_tags(tb)
            if tag('PageHeader') not in anc and tag('PageFooter') not in anc:
                issues.append('Textbox [%s] uses Globals!PageNumber/TotalPages outside PageHeader/PageFooter — deploy-time SoapException, not caught by reportsc.exe compile' % tb.get('Name'))
for i in issues: print('ISSUE:', i)
if issues: sys.exit(1)
print('RDL structural validation passed (%d textboxes) ✓' % len(names))
`.trim();

try {
    const out = execSync('python -c "' + pyScript.replace(/"/g, '\\"') + '"',
                         { encoding: 'utf8', stdio: 'pipe' });
    console.log(out.trim());
} catch (e) {
    console.error('Python RDL validation FAILED:');
    console.error(e.stdout || '');
    console.error(e.stderr || '');
    process.exit(1);
}
console.log('All checks passed ✓');
```

### Editing an Existing AxReport (PowerShell)

```powershell
$axPath    = "$modelRoot\AxReport\${objPrefix}[Name]Report.xml"
$utf8NoBom = New-Object System.Text.UTF8Encoding $false
$rawXml    = [System.IO.File]::ReadAllText($axPath, $utf8NoBom)
$xmlDoc    = New-Object System.Xml.XmlDocument; $xmlDoc.LoadXml($rawXml)
# DOM indexer — NOT XPath (xmlns="" children are in empty namespace)
$rdl       = [System.Net.WebUtility]::HtmlDecode(
    $xmlDoc.DocumentElement['Designs']['AxReportDesign']['Text'].InnerText)
# ... modify $rdl ...
# MANDATORY: if $rdl came from (or was previously round-tripped through) a reportsc.exe-compiled
# .rdl file, normalize any already-quoted Labels! expressions back to bare form BEFORE re-escaping —
# otherwise the next compile adds a second quote layer and silently reintroduces the double-quote
# deploy bug (see the Labels! quoting rule above), even if this edit doesn't touch a label control.
$rdl        = $rdl -replace '="Labels!(@[^"]+)"', '=Labels!$1'
$escaped    = $rdl -replace '&','&amp;' -replace '<','&lt;' -replace '>','&gt;'
$updatedXml = $rawXml -replace '(?s)<Text>.*?</Text>', "<Text>$escaped</Text>"
[System.IO.File]::WriteAllText($axPath, $updatedXml, $utf8NoBom)
```

> [!CRITICAL] **Do not use `[System.Text.RegularExpressions.Regex]::Escape()` here (or anywhere the result is written back to a file).**
> `-replace '(?s)<Text>.*?</Text>', "<Text>$escaped</Text>"` above works because `$escaped` is inserted literally as the replacement value — it is NOT passed through `Regex.Escape()`. If you instead build the replacement via `Regex.Escape($escaped)` (e.g. to "safely" interpolate it into a `-replace` pattern) and then strip backslashes with a follow-up `-replace '\\(.)','$1'`, every real CR/LF byte in the RDL gets corrupted into literal `r`/`n` text. The file still parses as valid XML, but `ReportsC.exe` will silently deserialize it into an **empty `<Body>`** with no error. Always verify after any embed/edit:
> ```powershell
> $decoded = [System.Net.WebUtility]::HtmlDecode($xmlDoc.DocumentElement['Designs']['AxReportDesign']['Text'].InnerText)
> if (-not ($decoded.Contains([char]13) -and $decoded.Contains([char]10))) { throw "CR/LF lost in embedded RDL — re-embed without Regex.Escape" }
> ```

### Syncing a VS-Edited RDL Back to AxReport XML (Node.js)

When the user edits the RDL inside VS designer and says "learn it" or "sync it":

```javascript
const fs = require('fs');
// Substitute <PackagesLocalDirectory>, <ModelModule>, <ModelDisplayName> per copilot-instructions.md — never hardcode a customer model name
const rdlPath = '<PackagesLocalDirectory>\\<ModelModule>\\Reports\\${objPrefix}[Name]Report.Report.rdl';
const axPath  = '<PackagesLocalDirectory>\\<ModelModule>\\<ModelDisplayName>\\AxReport\\${objPrefix}[Name]Report.xml';

const rdl      = fs.readFileSync(rdlPath, { encoding: 'utf8' });
const rdlBom   = rdl.charCodeAt(0) === 0xFEFF ? rdl.slice(1) : rdl;  // strip BOM if VS added one
// MANDATORY: normalize any already-quoted Labels! expressions back to bare form before re-escoding —
// a VS-designer-saved .rdl (or any .rdl previously produced by reportsc.exe) already has ONE layer of
// quote-wrapping around every Labels!@Module:Id; re-embedding it as-is causes the NEXT compile to add
// a SECOND layer, silently reintroducing the double-quote SOAP deploy bug even if this sync doesn't
// touch a label control directly.
const rdlClean = rdlBom.replace(/="Labels!(@[^"]+)"/g, '=Labels!$1');

// Encode: & FIRST, then < >
const enc = rdlClean.replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');

const axRaw   = fs.readFileSync(axPath, { encoding: 'utf8' });
const updated = axRaw.replace(/<Text>[\s\S]*?<\/Text>/, '<Text>' + enc + '</Text>');

if (updated === axRaw) { console.error('ERROR: <Text> block not found'); process.exit(1); }

fs.writeFileSync(axPath, updated, { encoding: 'utf8' });

// Verify
const check  = fs.readFileSync(axPath, { encoding: 'utf8' });
const tLen   = check.indexOf('</Text>') - check.indexOf('<Text>') - 6;
const dblEnc = check.indexOf('&amp;amp;') > 0;
console.log('<Text> len:', tLen, tLen > 2000 ? 'OK' : 'X');
console.log('& re-encoded:', dblEnc ? 'OK' : 'X — PageFooter &amp; missing');
if (tLen <= 2000 || !dblEnc) process.exit(1);
console.log('Sync complete OK');
```

> **Why `dblEnc` check?** After encoding, every `&` in the RDL (e.g., VB `&amp;` concat operator) becomes `&amp;amp;` in the AxReport XML. That is correct — SSRS decodes it back to `&amp;` at runtime. If `dblEnc` is false, the PageFooter `Page X of Y` expression will render broken.
