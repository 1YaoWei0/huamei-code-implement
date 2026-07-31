# MANDATORY ReportsC.exe Compile-and-Verify — "Design 为空" Diagnosis & Auto-Fix Runbook

> [!CRITICAL] **This step is not optional.** `xppc.exe` (X++ compile) and `SyncEngine.exe` (DB sync) do **not** compile the embedded RDL into a deployable report — they only validate X++ metadata references. Only **`ReportsC.exe`** (the dedicated SSRS report compiler, `<PackagesLocalDirectory>\bin\reportsc.exe`) actually parses the AxReport `<Text>` and produces the real `.Report.rdl` used by the Report Server. `d365-che-build` / `d365-che-buildsync` do **not** call it. If you skip this step, you can compile+sync cleanly and still ship a report whose Design is completely empty.
>
> **Rule: after creating OR editing ANY AxReport's embedded RDL, always run this section before declaring the task done — even if the X++ build succeeded with 0 errors.**

### Why this matters: ReportsC fails SILENTLY

If the embedded `<Text>` RDL is structurally invalid for the schema `ReportsC.exe` expects, it does **NOT** throw a build error. It logs only informational lines (`Compiling report XXX`), returns **exit code 0**, and writes an output `.rdl` with a near-empty default `<Body>` (just `<Height>` — no `<ReportItems>`, no `<Tablix>`). This is indistinguishable from success unless you inspect the *output file itself*.

### Step 1 — Run the compiler

```powershell
$pkgDir      = '<PackagesLocalDirectory>'                 # from copilot-instructions.md — never hardcode
$modelModule = '<ModelModule>'                              # e.g. Descriptor <ModelModule> value, NOT DisplayName
$reportName  = '${objPrefix}[Name]Report'
$outputDir   = "$pkgDir\$modelModule\Reports"

& "$pkgDir\bin\reportsc.exe" `
    -metadata="$pkgDir" `
    -modelmodule=$modelModule `
    -output="$outputDir" `
    -ReportNames=$reportName `
    -LabelsPath="$pkgDir\$modelModule\AxLabelFile"
```
> Pass full literal string values to `-output=`/`-metadata=` (avoid unquoted `$var` expansion pitfalls inside argument strings on some PowerShell hosts — verify the "Using the following parameter values" banner printed by `reportsc.exe` shows the *resolved path*, not a literal `$variableName`).

### Step 2 — Verify the compiled output, don't trust exit code alone

```powershell
$rdlOut  = "$outputDir\$reportName.Report.rdl"
$content = Get-Content -Raw -Path $rdlOut
$bodyStart = $content.IndexOf('<Body>'); $bodyEnd = $content.IndexOf('</Body>')
$bodyLen   = $bodyEnd - $bodyStart
$hasTablix = $content.Contains('<Tablix') -or $content.Contains('<ReportItems>' ) -and -not $content.Contains('<ReportItems />')

Write-Host "Output size:  $((Get-Item $rdlOut).Length) bytes"
Write-Host "Body length:  $bodyLen chars"
Write-Host "Has content:  $hasTablix"

if ($bodyLen -lt 500 -or -not $hasTablix) {
    Write-Warning "EMPTY / NEAR-EMPTY DESIGN DETECTED — proceed to Step 3 diagnosis. Do NOT report success."
}
```
**Heuristic:** a genuinely empty Design compiles to roughly 8–9 KB with `<Body><Height>...</Height></Body>` and no `<ReportItems>`. A real report with even one Tablix/Textbox is typically 30–50+ KB. Always compare byte size before/after any edit — a shrink after a "fix" is a red flag, not a good sign.

### Step 3 — If empty, diagnose in this exact order

1. **`<DisableIndividualTransformation />` present in `<AxReportDesign>`?** Remove it — always causes empty Body.
2. **Embedded `<Text>` RDL lost its real CR/LF bytes?** (root cause seen in production — see `axreport-rdl-embedding.md` Regex.Escape warning). Decode and check:
   ```powershell
   $decoded = [System.Net.WebUtility]::HtmlDecode($xmlDoc.DocumentElement['Designs']['AxReportDesign']['Text'].InnerText)
   $decoded.Contains([char]13)   # must be True
   $decoded.Contains([char]10)   # must be True
   ```
   If either is `False`, the RDL text was corrupted by a bad encode/replace roundtrip (classic cause: `Regex.Escape()` used to build a replacement string, followed by a backslash-stripping regex). **Fix: regenerate the RDL from a known-good source and re-embed using plain substring slicing (see `axreport-rdl-embedding.md`), never Regex.Escape.**
3. **RDL contains an element invalid for the schema version actually supported by this platform build?** Not every environment's `ReportsC.exe` supports the `2016/01` namespace advertised in some docs — some platform builds (confirmed: `Microsoft (R) X++ Compiler 7.0.7858.27`) only correctly round-trip `2010/01/reportdefinition`, and elements that only exist in `2016/01` (e.g. `<ReportParametersLayout>`) will fail deserialization with:
   ```
   Deserialization failed: The element 'Report' ... has invalid child element 'ReportParametersLayout' ...
   List of possible elements expected: ... (ReportParametersLayout NOT in this list)
   ```
   **Fix:** either (a) switch the whole RDL's `xmlns` to match what this platform's `ReportsC.exe` actually accepts (compare against a known-working OOB report's RDL — see Step 4), or (b) simply remove `<ReportParametersLayout>` entirely — SSRS auto-generates a default parameter panel layout when it is absent, so it is safe to omit.
   > To find the correct schema/namespace for the current environment, decompile/inspect an OOB report that is known to render correctly (e.g. `AssetBarcode`) and match its `xmlns` and element set exactly — don't assume the schema version from generic documentation.
4. **Is `ReportsC.exe` itself broken in this environment?** Rule this out by compiling a known-good OOB report with the same binary, e.g.:
   ```powershell
   & "$pkgDir\bin\reportsc.exe" -metadata="$pkgDir" -modelmodule=ApplicationSuite -output="$env:TEMP\ReportsCSanityCheck" -ReportNames=AssetBarcode
   ```
   If this produces a normal-sized `.rdl` with a populated `<Tablix>`, the compiler is fine and the problem is 100% in your own AxReport's embedded content — keep debugging Steps 1–3, don't suspect the tool.

### Step 4 — Re-verify after fix

Re-run Step 1 and Step 2. Only declare the Design fixed once the output `.rdl` byte size and `<Body>` content have visibly grown and contain the expected `<Tablix>`/`<Textbox>` elements. Then copy the freshly compiled `.rdl` to the model's `Reports\` folder if a stale copy exists there (VS designer reads from this path).

### Full deployment workflow (includes the mandatory ReportsC step)

```
1. X++ compile      → d365-che-build / d365-che-buildsync
2. DB sync          → d365-che-sync  (new TempDB fields)
3. Report compile   → this file: reportsc.exe + verify (MANDATORY, not covered by step 1)
4. Deploy SSRS       → VS: right-click project → Deploy Reports
5. Verify           → Open menu item, run report, check data + Page X of Y footer
```
