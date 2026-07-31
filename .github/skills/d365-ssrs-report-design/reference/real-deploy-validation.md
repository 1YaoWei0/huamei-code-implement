# Real-Deploy Validation — Don't Trust VS Designer Preview or XML Well-Formedness Alone

Several of the errors in `common-errors.md` / `barcode-controls.md`, `bold-font-styling.md`, `blank-pages.md`, `repeating-table-header.md` (parameter panel cell mismatch, duplicate names, `ColSpan` in `TablixCell`, `TablixColumnHierarchy` `KeepWithGroup`/`RepeatOnNewPage` restrictions, `ConsumeContainerWhitespace` placement) are **NOT caught** by:
- XML well-formedness checks (`[xml]$x = Get-Content ... -Raw` parses fine)
- The §"MANDATORY SELF-VALIDATION" Python structural rules at the top of this skill
- Visual Studio Report Designer's Preview tab (which also has its own caching — see below)

They are only caught by the **real SSRS `ReportService2010` SOAP API**, which runs the actual server-side schema + semantic validation used at deploy time. Treat that API as the final authority — always validate against it before telling the user a fix is complete, **including when re-applying or "syncing" a change the user made manually** (a manual edit is not proven correct just because it was saved).

**Standard workflow (PowerShell, must use Windows PowerShell — `New-WebServiceProxy` is unavailable in PowerShell 7+):**
```powershell
$rdlPath  = "<path to .rdl>"
$testName = "ValidationTest_" + (Get-Random)
$proxy    = New-WebServiceProxy -Uri "http://localhost/ReportServer/ReportService2010.asmx?wsdl" -UseDefaultCredential
$bytes    = [System.IO.File]::ReadAllBytes($rdlPath)
$warnings = $null
try {
    $proxy.CreateCatalogItem("Report", $testName, "/", $true, $bytes, $null, [ref]$warnings) | Out-Null
    if ($warnings) { $warnings | ForEach-Object { Write-Host "WARNING: $($_.Message)" } } else { Write-Host "No warnings" }
    $proxy.DeleteItem("/$testName")   # clean up the temp test item
} catch {
    Write-Host "DEPLOY ERROR: $($_.Exception.Message)"   # this is the exact error VS would show
}
```
Only after this returns 0 warnings/errors, re-embed the RDL into the `AxReport` XML wrapper (see `axreport-rdl-embedding.md` / `reportsc-compile-verify.md`) and, if pushing directly to the live report server for a fast round-trip, call `CreateCatalogItem` again targeting the real deployed path (e.g. `"/Dynamics"`) instead of X++ compiling — useful for iterating on layout/style-only changes without a full `d365-che-buildsync`, but still requires the X++ metadata (`AxReport.xml`) to be updated so the *next* real compile/deploy doesn't regress the change.

> **VS Designer Preview cache trap:** Editing the `.rdl` file directly (outside VS) and expecting the already-open Report Designer's Preview tab to reflect it will fail even after switching tabs — VS caches both the open editor buffer and, separately, the compiled D365 Application Explorer metadata. If a change "isn't showing" after a confirmed-successful deploy, don't assume the deploy failed — verify independently via `GetItemDefinition` against the real deployed catalog item, or have the user print/preview directly from the D365 client instead of the VS designer.
