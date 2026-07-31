---
name: d365-ssrs-rdl-schema-validate
description: Validates D365 F&O SSRS report RDL structure against the real ReportDefinition.xsd schema. Supports both compiled .rdl files and AxReport metadata XML files with embedded HTML-encoded RDL. Detects authoritative schema violations such as invalid element nesting, missing required elements, invalid attributes, and incorrect XML structure before reportsc.exe compilation or Visual Studio design loading. Use this skill whenever creating or editing SSRS report designs to ensure structural correctness beyond hand-written validation rules.
---

> **Purpose:** Validate a D365 F&O SSRS report Design (either a compiled `.rdl` file, or an
> `AxReport` `.xml` source file with the RDL embedded as HTML-encoded text in its `<Text>` element)
> against the **real** `ReportDefinition.xsd` schema — not a hand-coded approximation of it.

## Why this skill exists

The companion skill `d365-ssrs-report-design` has long relied on a hand-rolled, manually-coded set
of structural rules (`self-validation-script.md`) to catch invalid RDL before it reaches
`reportsc.exe`. That approach can only ever catch rules someone thought to encode by hand.

A real production bug proved the gap: `<SortExpressions>` was nested as a **child of `<Group>`**
instead of as a **sibling of `<Group>` within `<TablixMember>`**. This is a textbook schema
violation — but none of the 16 hand-coded rules happened to check for it, so it shipped, and only
surfaced when a user tried to open the report Design in Visual Studio and got a cryptic
`Deserialization failed` error.

Validating directly against the actual `ReportDefinition.xsd` schema catches **any** such violation
immediately and authoritatively, with no risk of missing a rule nobody thought to hand-code. This
skill is the authoritative structural check; the hand-rolled script in `d365-ssrs-report-design`
still has independent value for the semantic/business-logic rules that plain XSD validation cannot
express (see "Division of responsibility" below).

## When to use this skill

- **Every time** an AxReport's embedded RDL is created or edited (as part of the mandatory
  create/edit workflow in `d365-ssrs-report-design`, run this immediately after the hand-rolled
  self-validation script and before `reportsc.exe` compile).
- Standalone, any time you want to authoritatively check whether an RDL/AxReport file is
  schema-valid — e.g. when diagnosing an existing "Deserialization failed" error from Visual Studio,
  or before committing/deploying a report.

## Setup (once per environment)

```powershell
python -m pip install -r "<this-skill-folder>\scripts\requirements.txt"
```

This installs the `xmlschema` package (pure-Python, no native `lxml`/`libxml2` build dependency —
safe to install on locked-down Windows CHE/dev boxes).

## Usage

```powershell
python "<this-skill-folder>\scripts\validate_rdl_schema.py" "<path-to-file>"
```

`<path-to-file>` can be either:
- A compiled `.rdl` file (e.g. the output of `reportsc.exe`, or a file opened directly in the
  Visual Studio RDL designer), OR
- An `AxReport` metadata `.xml` file (e.g. `Metadata\<Model>\<Model>\AxReport\MyReport.xml`) — the
  script automatically detects this case, extracts the embedded `<Text>` element, and HTML-decodes
  it before validating.

Optional flag:
```powershell
python validate_rdl_schema.py "<path-to-file>" --xsd "<path-to-a-different-ReportDefinition.xsd>"
```
Defaults to the `ReportDefinition.xsd` bundled in this skill's `scripts\` folder.

### Exit codes

| Code | Meaning |
|---|---|
| `0` | The RDL is fully schema-valid |
| `1` | One or more schema violations found — details printed to stdout with the XPath location and reason for each |
| `2` | Setup/usage error (file not found, `xmlschema` not installed, input not well-formed XML, etc.) |

### Example output — violation found

```
SCHEMA VALIDATION FAILED — 1 violation(s) found in 'AlexCopilotBOPISReport.xml':

[1] unknown location — path: /Report/ReportSections/ReportSection/Body/ReportItems/Tablix[1]/TablixRowHierarchy/TablixMembers/TablixMember/Group
    Unexpected child with tag '{http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition}SortExpressions' at position 2.
```

The `path` tells you exactly which element in the document tree is invalid; the message tells you
exactly what's wrong (an unexpected child element, missing required element, wrong type, wrong
attribute, etc.) — this is real schema-validator output, not a guess.

### Example output — clean

```
SCHEMA VALIDATION PASSED — 'AlexCopilotBOPISReport.xml' is fully valid against ReportDefinition.xsd ✓
```

## Namespace handling

D365's `reportsc.exe` may emit RDL declaring either the `2010/01` or `2016/01`
`reportdefinition` namespace depending on platform build. The script reads the bundled XSD's own
declared `targetNamespace` at runtime and, if the RDL being validated declares a **different**
`.../reporting/<version>/reportdefinition` namespace, transparently remaps it to match for
validation purposes only — the file on disk is never modified. A `NOTE:` line is printed whenever
this remap occurs. This makes the check robust regardless of which namespace version the bundled
XSD or the target RDL happens to use.

## Division of responsibility with `d365-ssrs-report-design`

| Check | Where |
|---|---|
| Any genuine RDL schema violation (wrong element nesting/order, invalid child, missing required element, wrong attribute, etc.) | **This skill** (authoritative — real XSD) |
| Sibling-Textbox absolute-position overlap | `self-validation-script.md` Rule 10 (geometry, not a schema concept) |
| Page-width overflow (`Left + Width` exceeding printable width) | `self-validation-script.md` Rule 15 (layout math, not a schema concept) |
| `Globals!PageNumber`/`TotalPages` used outside `PageHeader`/`PageFooter` | `self-validation-script.md` Rule 9 (schema allows the string content anywhere `Value` is legal; the restriction is an SSRS runtime/deploy rule, not an XSD structural rule) |
| `Labels!` expression double-quoting | `self-validation-script.md` Rule 13 (string-content convention, not schema-checkable) |
| Long Textbox concatenating multiple `Fields!` references | `self-validation-script.md` Rule 14 (style warning, not a violation) |
| Fake single-column Tablix anti-pattern | `self-validation-script.md` Rule 11 (design-pattern heuristic, not a schema violation) |

Run **both** — this skill for authoritative structural correctness, the hand-rolled script for the
semantic rules above — every time an RDL is written or edited. Neither alone is sufficient.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `ModuleNotFoundError: No module named 'xmlschema'` | Run the Setup step above |
| `ERROR: Input file not found` | Check the path; both `.rdl` and AxReport `.xml` are supported |
| `ERROR: '<path>' is not well-formed XML` / parse error | The embedded `<Text>` content itself is corrupted (e.g. lost CR/LF bytes from a bad `Regex.Escape()` round-trip — see `d365-ssrs-report-design/reference/axreport-rdl-embedding.md`) before it's even a schema question — fix well-formedness first |
| Validation passes here but `reportsc.exe` still fails | Extremely unlikely if this passes, but if it happens, compare the bundled `ReportDefinition.xsd` version against your platform's actual `reportsc.exe` build — some newer RDL elements may not exist in an older XSD copy |
| `python`/`pip` not found | Install Python 3.8+ first (see `d365-ssrs-report-design` skill's environment notes, or standard Python setup docs) |
