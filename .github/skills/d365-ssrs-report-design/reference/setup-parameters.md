# SSRS Report Design — Setup Parameters

## Tokens Used Throughout This Skill

Resolve these before writing or editing any RDL/AxReport content. Never hardcode a customer-specific
model name or prefix — always read them from `copilot-instructions.md` (or ask the user if absent).

| Token | Description | Example |
|-------|-------------|---------|
| `$objPrefix` | Model object-naming prefix | `AlexCopilot` |
| `[Name]` | Report base name (no prefix/suffix) | `POReceiver` |
| `$modelName` / `<ModelModule>` | Descriptor `<ModelModule>` value (no spaces) — used for `-modelmodule` in `reportsc.exe` | `AlexCopilot` |
| `<ModelDisplayName>` | Descriptor `<Name>`/`<DisplayName>` (spaces OK) — source subfolder under the package | `AlexCopilot` |
| `$modelRoot` | `<PackagesLocalDirectory>\<ModelModule>\<ModelDisplayName>` — where `AxReport\*.xml` lives | `K:\AosService\PackagesLocalDirectory\AlexCopilot\AlexCopilot` |
| `$pkgDir` / `<PackagesLocalDirectory>` | PLD root — where OOB reference reports and `bin\reportsc.exe` live | `K:\AosService\PackagesLocalDirectory` |

## Derived Names

| Object | Pattern | Example |
|---|---|---|
| `AxReport` | `${objPrefix}[Name]Report` | `AlexCopilotPOReceiverReport` |
| TempDB dataset name (RDL `<DataSet Name="...">` / AxReport `<AxReportDataSet><Name>`) | `${objPrefix}[Name]Tmp` | `AlexCopilotPOReceiverReportTmp` |
| DP class (for `{DP}_DynamicParameter` naming) | `${objPrefix}[Name]DP` | `AlexCopilotPOReceiverReportDP` |
| AOT Query (for `AOTQuery` custom property) | `${objPrefix}[Name]Query` | `AlexCopilotPOReceiverReportQuery` |

## Key Paths

```
AxReport source (embeds RDL as <Text>):
  <PackagesLocalDirectory>\<ModelModule>\<ModelDisplayName>\AxReport\${objPrefix}[Name]Report.xml

Standalone .rdl (VS designer edits this; also reportsc.exe's -output target):
  <PackagesLocalDirectory>\<ModelModule>\Reports\${objPrefix}[Name]Report.Report.rdl

reportsc.exe (dedicated SSRS report compiler — NOT the same as xppc.exe):
  <PackagesLocalDirectory>\bin\reportsc.exe

OOB reference report (known-good, use to sanity-check reportsc.exe / compare schema):
  <PackagesLocalDirectory>\ApplicationSuite\Foundation\AxReport\AssetBarcode.xml
  <PackagesLocalDirectory>\ApplicationSuite\Foundation\Reports\AssetBarcode.Report.rdl
```

## Scope of This Skill

This skill covers **only the report Design/RDL content** — creating, editing, validating, and
compiling the `AxReport`'s embedded RDL. It does **not** cover the surrounding X++ scaffolding
(`AxQuery`, TempDB table, Contract, UIBuilder, DP, Controller, menu item, security privilege,
`rnrproj` wiring, Print Management). For those, use the parent skill `d365-build-ssrs-report`,
which delegates to this skill for anything Design/RDL-related.
