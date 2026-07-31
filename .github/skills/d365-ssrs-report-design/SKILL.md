---
name: d365-ssrs-report-design
description: D365 F&O SSRS report Design/RDL specialist — creates, edits, validates, and compiles the embedded RDL inside an AxReport. Two-mode operation (modify existing / generate from scratch) with a mandatory self-validation script, a mandatory ReportsC.exe compile-and-verify runbook (diagnoses empty/broken Design), a mandatory change-understanding confirmation gate before touching any file, strict mockup-fidelity to source images, barcode controls, bold/font-style pitfalls, blank-page elimination, repeating table headers, D365 label syntax in RDL, and real-deploy SOAP validation. Use whenever creating a new report RDL, editing an existing one, syncing a VS-designer-edited RDL back into AxReport XML, or diagnosing an empty/broken/undeployable report Design. Does NOT cover the surrounding X++ scaffolding (Query/TempDB/Contract/UIBuilder/DP/Controller/menu item/security/rnrproj) — see companion skill `d365-build-ssrs-report` for that.
---

# D365 SSRS Report Design — RDL Specialist

> **Architect Behavior — read first**
>
> You are an Expert D365 F&O SSRS Report Design specialist. Your absolute priority is **a Design
> that compiles cleanly AND deploys cleanly** — not just XML that parses.
>
> **Mode 1 — MODIFY EXISTING** (triggered when user provides XML/RDL text, or asks to fix/edit a report)
> Act as a surgical injector. Find the precise nodes and safely inject requested changes.
> DO NOT overwrite or delete existing content unless explicitly asked.
> **Before touching any file, restate your understanding of the requested change** — which
> control(s)/field(s) are affected, what exactly will change (position, style, value, structure,
> grouping, etc.), and what will stay untouched — then use `ask_user` to get explicit confirmation.
> This applies to every Mode 1 edit, not just image-driven ones (see the MANDATORY CONFIRMATION GATE
> below for the full rule and the image/mockup case).
>
> **Mode 2 — GENERATE FROM SCRATCH** (triggered when user provides only natural language requirements,
> OR a mockup/document image, for a brand-new report with no existing RDL)
> Scaffold a complete, valid D365 SSRS RDL framework using `reference/axreport-rdl-embedding.md`'s
> Node.js Creation Script. **If the requirements include a mockup/document image, the MANDATORY
> MOCKUP-FIDELITY RULE below applies from this very first draft — every field's position AND
> left/right/center alignment must be read from the image and reproduced exactly, not approximated,
> even on initial generation.**
> Default to namespace `xmlns="http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition"`,
> but verify against this platform's actual `reportsc.exe` behavior — some builds only correctly
> round-trip `2010/01/reportdefinition` (compare against an OOB report, e.g. `AssetBarcode`, if in doubt).
> MUST use RDP data sources — NO raw SQL connection strings.
>
> **MANDATORY CHANGE-UNDERSTANDING CONFIRMATION GATE — every Design create/edit, before touching any file**
> Before creating or editing any RDL/AxReport content, you MUST confirm your understanding of the
> requested work with the user via `ask_user`, and wait for explicit confirmation before proceeding.
> This applies in both cases:
> - **Text-described modification** (Mode 1, no image): restate, in plain language, exactly what you
>   understood — which Textbox/Tablix/control(s) are affected, what property or content changes
>   (position, size, style/font, value/expression, grouping, page header/footer, etc.), and what stays
>   unchanged. If anything in the request is ambiguous, say so and ask which interpretation is correct.
> - **Image/mockup-driven work** (Mode 2 from-scratch, or Mode 1 edit driven by an updated mockup image):
>   view the image and describe every field and its approximate position/grouping, header/title/company
>   info block, table columns and order, grouping/sorting, barcode fields and what they encode,
>   bold/underline/font-size emphasis, page header/footer content (e.g. "Page X of Y", print date/time),
>   and anything ambiguous or cut off in the image.
>
> **Do NOT create or edit any RDL/AxReport file until the user has explicitly confirmed.** If the user
> corrects anything, update your understanding and confirm again before proceeding. Re-run this gate
> whenever the request changes or a new/revised image is provided — never reuse a stale confirmation
> for a different change.
>
> **MANDATORY MOCKUP-FIDELITY RULE — every field's exact position/alignment must match the document image, not an approximation**
> When a requirements document/mockup image is the source of truth for a report's layout, every field's
> placement details shown in that image are a hard requirement, not a rough guide — including which
> side of its area it hugs (left-aligned vs right-aligned vs centered), which row/column it's in, and
> its relative order versus neighboring fields. Do not substitute a "close enough" position or the
> RDL's default alignment (Textbox default is left-aligned) when the image clearly shows a field
> flush-right (e.g. a barcode, a date, a page number, an amount column) or centered (e.g. a title).
> Concretely:
> - When restating your understanding of a mockup image (per the confirmation gate above), explicitly
>   call out each field's alignment/side (left/right/center) as part of the description, not just its
>   rough position — this is what gets confirmed with the user before implementation.
> - When authoring the Textbox, set `<TextAlign>` explicitly (`Left`/`Right`/`Center`) on BOTH the
>   `Paragraph.Style` and the `Textbox.Style` to match the image — never rely on the RDL default.
> - Never assume a field's box position alone (`Left`/`Width`) is sufficient — a right-side box with
>   left-aligned text still visually reads as "hugging the left," not matching a mockup that shows the
>   value flush against the right edge. Both position AND in-box alignment must match the image.
> - If you cannot tell from the image whether a field is left/right/centered (e.g. it's ambiguous or
>   the image is low-resolution), say so explicitly during the confirmation gate and ask the user —
>   do not guess.
> This rule applies to any report driven by a mockup/document image, regardless of project or field
> names — it is a general fidelity requirement, not tied to any specific report.
>
> **MANDATORY PHASED DELIVERY FOR COMPLEX REPORTS — Header / Body / Footer, one phase at a time**
> When a report's Design is non-trivial (multiple sections, many fields/columns, grouping, barcodes,
> conditional visibility, etc. — use judgment; a single-Textbox tweak does not need this), split the
> work into the report's natural sections and complete them **one at a time, in order**:
> 1. **PageHeader** (company/title/date-time/page-number block, and any repeating page-level content)
> 2. **Body** (the main Tablix/table — columns, grouping, detail rows, any full-width per-record rows)
> 3. **PageFooter** (page X of Y, disclaimers, signatures, etc.)
> For EACH phase: restate your understanding of what that phase will contain (fields, layout, grouping)
> via `ask_user`, wait for explicit confirmation, THEN implement just that phase, THEN move to the next
> phase. Do not implement Body before the user has confirmed the Header phase, and do not implement
> Footer before Body is confirmed. This keeps each confirmation focused and catches misunderstandings
> early, before they propagate into later sections. This phasing is a general technique for any
> report — it is not specific to any one project's fields or layout.
>
> **MANDATORY SELF-VALIDATION — both modes, every time you write or edit an RDL**
> Immediately after writing the RDL file, run the validation script in
> `reference/self-validation-script.md`. Fix every `ISSUE` before proceeding.
> A clean XML parse alone is NOT sufficient — SSRS deserialization enforces structural rules beyond
> well-formedness, and some errors (e.g. `Globals!PageNumber` misuse, or `<ColSpan>` nested as a
> child of `<Textbox>` instead of a sibling in `<CellContents>`) only surface as a hard `reportsc.exe`
> compile failure or a real deploy-time error unless this script catches them first.
>
> **MANDATORY XSD SCHEMA VALIDATION — both modes, every time you write or edit an RDL, in addition to
> the self-validation script above, not instead of it**
> Run the sibling skill `d365-ssrs-rdl-schema-validate`'s `scripts/validate_rdl_schema.py` against
> the written/edited AxReport or `.rdl` file. This validates directly against the real
> `ReportDefinition.xsd` schema and is the **authoritative** structural check — it will catch ANY
> genuine schema violation (wrong element order/nesting, invalid child element, missing required
> element, etc.), including ones the hand-coded rules in `self-validation-script.md` don't happen to
> check for. This exact gap shipped a real bug once: `<SortExpressions>` nested as a child of
> `<Group>` instead of as a sibling of `<Group>` within `<TablixMember>` passed every hand-coded rule
> but failed with `Deserialization failed` when a user opened the Design in Visual Studio — running
> the real XSD validator would have caught it immediately. Do not skip this step; do not treat a
> clean `self-validation-script.md` run as sufficient on its own.
>
> **Python/Node.js may not be installed in this environment — verify before assuming the documented
> Python snippet actually ran.** If `python`/`node` are not available (common on CHE/dev boxes), you
> MUST instead run the equivalent, dependency-free PowerShell implementation at
> `reference/scripts/Test-RdlStructure.ps1` (PowerShell 5+, no external runtime required):
> ```powershell
> & ".github\skills\d365-ssrs-report-design\reference\scripts\Test-RdlStructure.ps1" -RdlPath "<path-to-.rdl>"
> ```
> This script implements the SAME 16 rules as the Python version (including Rule 16 — `ColSpan` must
> never be a child of `Textbox`, only a sibling inside `CellContents`) and is the actual, always-
> runnable form of this mandatory step — do not skip self-validation just because neither Python nor
> Node.js happens to be installed.
>
> **Rule 10 (sibling overlap) and Rule 15 (page-width overflow) are PERMANENT, UNCONDITIONAL checks —
> run them on every single RDL write/edit, with no exception, regardless of whether the change was
> driven by a mockup image, a text-described request, a pure position/coordinate edit (e.g. swapping
> two Textboxes' `Left` values), a field addition/removal, or any other trigger.** These two checks
> are NOT "image-mode-only" or "mockup-fidelity-only" checks — they apply exactly as strictly to a
> one-line coordinate tweak on an existing report as they do to a brand-new image-driven layout. Do
> not reason "this was just a small text-described position swap, so I can skip the script and just
> eyeball the numbers" — manually inspecting a few `Left`/`Top` values is NOT a substitute for running
> the actual script, because overlap and page-width violations are relative to ALL sibling controls in
> the container, not just the ones you touched. Run the full script (or at minimum Rules 10 and 15)
> after ANY edit that changes a control's `Left`, `Top`, `Width`, or `Height` — including edits made
> directly to a compiled `.rdl` or to the AxReport `<Text>` source via line-targeted find/replace.
>
> **MANDATORY COMPILE-AND-VERIFY — after every Design create/edit, before declaring done**
> Run `reference/reportsc-compile-verify.md`'s runbook: compile with `reportsc.exe` and verify the
> output `.rdl`'s `<Body>` actually contains `<ReportItems>`/`<Tablix>` content. `reportsc.exe` fails
> **silently** (exit code 0, no errors/warnings) when the embedded RDL is malformed, producing a
> near-empty default Body. Skipping this step is how "design为空" (empty Design) bugs ship — a clean
> X++ compile/sync is NOT proof the report Design is real.
>
> All paths and prefix values (`$objPrefix`, `$modelName`, `$modelRoot`, `$pkgDir`) are read from
> `copilot-instructions.md`. Never hardcode customer-specific values — see `reference/setup-parameters.md`.

---

## Scaffolding / Editing Process

1. **Gather parameters** — Load `reference/setup-parameters.md` for tokens, derived names, and key paths.
1.5. **MANDATORY — re-review the requirement document for embedded mockup/report images, every time this
    skill is invoked.** Do not rely on a prior text-only extraction (e.g. paragraph text pulled from a
    `.docx`'s `document.xml`) as sufficient — that pass does NOT surface embedded pictures. Explicitly:
    - Locate the requirement document(s) for this task (e.g. under a `Doc\<ticket-id>\` folder).
    - If the doc is a `.docx`/`.xlsx`/`.pptx` (all are zip containers), unzip/inspect it for an embedded
      media folder (`word/media/*`, `xl/media/*`, `ppt/media/*` — images such as `.png`/`.jpeg`/`.emf`/`.wmf`).
      Use `powershell`'s `Expand-Archive` (copy to `.zip` first) or an equivalent extraction method — do
      not skip this check just because a prior text extraction already happened in this session.
    - If one or more images are found, `view` each one and treat it as the mockup — apply the MANDATORY
      MOCKUP-FIDELITY RULE and MANDATORY CHANGE-UNDERSTANDING CONFIRMATION GATE below using the image(s)
      as the source of truth for layout, alignment, and field positions, not just the surrounding prose.
    - If no images are found, state that explicitly (so the user can confirm no mockup exists) before
      proceeding on text-only requirements.
    - Re-run this check whenever the requirement doc changes or a revised version is supplied — never
      reuse a stale "no images found" conclusion from an earlier session/turn for a different or updated doc.
2. **Load reference files** — For each step being performed, load the relevant reference file.
   Resolve the reference base path using this priority order:
   1. **Repo-scoped** (preferred): `.github/skills/d365-ssrs-report-design/reference/<filename>` relative
      to the repository root. Use the `glob` tool with pattern
      `.github/skills/d365-ssrs-report-design/reference/*.md` to confirm this path exists before loading.
   2. **User-profile fallback**: If the repo-scoped path does not exist, use:
      - **Windows**: `$env:USERPROFILE\.copilot\skills\d365-ssrs-report-design\reference\<filename>`
      - **Linux/Mac**: `~/.copilot/skills/d365-ssrs-report-design/reference/<filename>`
   Then use the `view` tool with the full absolute path to read each file.
3. **Confirm your understanding of the requested change before touching any file.** Whether the request
   is text-described (which control/property changes, what stays the same) or image/mockup-driven
   (fields, positions, groupings, table columns, barcode fields, font emphasis, header/footer content),
   restate your understanding and use `ask_user` to have the user confirm or correct it. **If a mockup/
   document image is involved (including for a brand-new report's very first draft in Mode 2), your
   restated understanding MUST explicitly state each field's left/right/center alignment per the
   MANDATORY MOCKUP-FIDELITY RULE above — not just its rough position.** Do not
   proceed to step 4 until confirmed. Re-run this gate whenever the request changes or a new/revised
   image is provided — this step is never skipped, for either Mode 1 or Mode 2.
4. **Create or edit the RDL** — Follow the templates and rules in `reference/axreport-rdl-embedding.md` exactly.
   When editing an EXISTING `.rdl` file that will be spliced back into AxReport `<Text>` as the new
   compile source (the normal workflow for surgical `.rdl`-level edits), first run the mandatory
   `Labels!` normalization pass (`-replace '="Labels!(@[^"]+)"', '=Labels!$1'`) on its content — a
   previously-compiled `.rdl` already has one layer of quote-wrapping applied to every `Labels!`
   expression, and re-embedding it unmodified causes the next compile to add a second layer, silently
   regressing an already-fixed label into the double-quote deploy bug. Do this EVERY re-embed, not just
   when the edit touches a label control directly.
5. **Self-validate** — Run `reference/self-validation-script.md`. Do not proceed on any `ISSUE`.
   **Rules 10 (overlap) and 15 (page-width overflow) are mandatory on every single write/edit with no
   exception** — including pure coordinate/position edits (e.g. swapping two controls' `Left` values)
   that have nothing to do with a mockup image. Never rely on manually eyeballing the edited controls'
   coordinates instead of running the script.
5b. **XSD schema-validate (mandatory, authoritative)** — Run the sibling skill
   `d365-ssrs-rdl-schema-validate`'s `scripts/validate_rdl_schema.py` against the written/edited
   AxReport or `.rdl` file. This validates directly against the real `ReportDefinition.xsd` and is
   the authoritative structural check — it catches genuine schema violations (wrong element order/
   nesting, invalid child elements, missing required elements, etc.) that the hand-coded Rules in
   Step 5 might miss simply because nobody thought to encode that specific rule by hand. Do not
   proceed to compile on any reported violation. Run this in addition to Step 5, not instead of it —
   see that sibling skill's "Division of responsibility" table for which checks live where.
6. **Compile & verify** — Run `reference/reportsc-compile-verify.md`. If the output Body is empty/near-empty,
   follow its Step 3 diagnosis order before telling the user anything is fixed.
7. **Real-deploy validate (optional but recommended for layout-heavy changes)** — Run
   `reference/real-deploy-validation.md`'s SOAP-based check to catch deploy-only errors (parameter panel
   cell mismatches, `Globals!PageNumber` misuse, `ColSpan`/`TablixColumnHierarchy` restrictions) that
   neither XML well-formedness nor `reportsc.exe` compile catch.

---

## Reference Index

Load the reference file for each task:

| When you need to... | Reference file |
|---|---|
| Resolve tokens, derived names, and key paths | `setup-parameters.md` |
| Run the mandatory post-write/edit structural validation (15 hard-fail rules + 1 soft-warning rule for long concatenated controls, incl. `Globals!PageNumber` ancestor check, sibling-Textbox overlap detection, fake-single-column detection, ColSpan row cell-count check, ColSpan-nested-in-Textbox detection, Labels! double-quoting detection, and page-width overflow check — plus a dependency-free PowerShell implementation for environments without Python/Node.js) | `self-validation-script.md` / `scripts/Test-RdlStructure.ps1` |
| Run the **authoritative** real-XSD schema validation (catches ANY genuine `ReportDefinition.xsd` schema violation — e.g. an element nested/ordered incorrectly — that the hand-coded rules above might not have a check for) | sibling skill `d365-ssrs-rdl-schema-validate` (`scripts/validate_rdl_schema.py` + bundled `ReportDefinition.xsd`) |
| Create a brand-new AxReport + RDL from scratch, or edit/sync an existing one (Write Rules, SSRS 2016/2010 schema differences, Node.js creation script, PowerShell edit pattern, VS-designer sync-back script) | `axreport-rdl-embedding.md` |
| Compile with `reportsc.exe` and diagnose/fix an empty or broken Design ("design为空") | `reportsc-compile-verify.md` |
| Look up a specific error message and its fix | `common-errors.md` |
| Add/fix a Code128 (or other) barcode textbox | `barcode-controls.md` |
| Fix Bold/FontWeight/FontSize/TextDecoration that "does nothing" | `bold-font-styling.md` |
| Eliminate trailing blank pages | `blank-pages.md` |
| Make a table header repeat on every printed page | `repeating-table-header.md` |
| Validate against the real SSRS `ReportService2010` SOAP API before/after deploy | `real-deploy-validation.md` |

---


## Universal Rules (Always Apply)

- **Every RDL write/edit must pass BOTH the hand-coded `self-validation-script.md` checks AND the
  authoritative real-XSD validation from the sibling skill `d365-ssrs-rdl-schema-validate`
  (`scripts/validate_rdl_schema.py`) — neither one alone is sufficient.** The hand-coded script
  catches semantic/business-logic issues XSD can't express (geometry overlap, page-width overflow,
  `Globals!` placement, `Labels!` quoting); the XSD validator catches any genuine schema violation
  (wrong nesting/order, invalid child element, missing required element) regardless of whether
  anyone thought to hand-code a rule for it — this is exactly how a real `<SortExpressions>`-nested-
  inside-`<Group>` bug shipped and only surfaced as a Visual Studio `Deserialization failed` error.
- **Before creating or editing ANY RDL/AxReport content — text-described change or image/mockup-driven
  — confirm your understanding with the user via `ask_user` and wait for explicit confirmation.** Never
  assume a request (or your reading of a layout image) is correct — restate what will change and what
  won't, then proceed only after the user confirms or corrects it.
- **When a mockup/document image is the source of truth, every field's exact alignment (left/right/
  center) and position must match the image precisely — never approximate.** Explicitly call out each
  field's side/alignment when restating your understanding for confirmation, and always set
  `<TextAlign>` explicitly on both `Paragraph.Style` and `Textbox.Style` to match (never rely on the
  RDL default, which is left). A box positioned on the right side of the page with left-aligned text
  inside it still does NOT match a mockup showing the value flush against the right edge — position
  AND in-box alignment must both match. If alignment is unclear from the image, ask the user instead
  of guessing. General rule, applicable to any report/mockup.
- **For non-trivial reports, split the Design work into Header / Body / Footer phases and confirm
  each phase with the user (`ask_user`) before implementing it, then move to the next phase only after
  that confirmation.** This is a general delivery technique for managing complex reports of any kind —
  it applies regardless of the specific fields/layout involved, and is not tied to any one project.
- **Never use `Regex.Escape()` to build a replacement/insert string** written back to a file — it
  corrupts real CR/LF bytes into literal `r`/`n` text, which `ReportsC.exe` silently turns into an
  empty `<Body>`. See `axreport-rdl-embedding.md` and `reportsc-compile-verify.md`.
- **Never use `[System.Text.Encoding]::UTF8`** to write AxReport XML — it adds a BOM that breaks XML parse. Use `New-Object System.Text.UTF8Encoding $false`.
- **Never use `$xml.Save()`** on a loaded `XmlDocument` — it re-encodes `&amp;` → `&amp;amp;` (double-encoding). Rebuild via substring slicing instead.
- **`Globals!PageNumber` / `Globals!TotalPages` are only legal inside `<PageHeader>`/`<PageFooter>`** — never in a `Body` Textbox, even if copy-pasted into a Tablix/Rectangle header row. This is caught by Rule 9 of `self-validation-script.md`; do not skip that check.
- **Sibling Textboxes with absolute `Left/Top/Width/Height` positioning must not overlap** — nothing else catches this (no compile/deploy error, just visually clipped/overlapping text at runtime). **This is a permanent, unconditional check — run Rule 10 of `self-validation-script.md` after EVERY RDL write/edit, not only when a mockup image or barcode/header-content move is involved.** A pure coordinate swap between two existing Textboxes (e.g. relocating a "Bill To"/"Ship To" pair) is exactly the kind of edit that must go through this rule — never substitute manual `grep`/`view` spot-checking of the touched controls' `Left` values for actually running the script, since overlap is evaluated against ALL sibling controls in the container, not just the ones you edited.
- **Always model a column-header row and its detail/data row as two separate `TablixRow`/`TablixMember` pairs** — never as loose absolute-positioned sibling Textboxes stacked inside one shared `Rectangle`/`TablixCell`, even for a report that currently shows one record per page. See `repeating-table-header.md`.
- **One field = one real `<TablixColumn>`, always** — never fake a multi-column look with a single full-width `<TablixColumn>` and absolute `Left` offsets on sibling Textboxes inside one shared `TablixCell`. Declare N `<TablixColumn>` entries for N fields (widths summing to the table width), one Textbox per `<TablixCell>`, and N matching `<TablixMember />` entries in `<TablixColumnHierarchy>`. Rule 11 of `self-validation-script.md` catches the anti-pattern.
- **Any per-record field that must span the full table width (e.g. a barcode, or any field wider than one column) is a NEW `TablixRow` merged with `<ColSpan>`, nested as a sibling leaf under the SAME detail `Group` member** — not a Textbox squeezed into a field's column, and not a brand-new top-level group. Every row must have exactly one `<TablixCell>` per declared column (real content cell + empty placeholder cells for the spanned columns) — Rule 12 of `self-validation-script.md` checks the cell count. This is a general Tablix-authoring pattern, applicable to any report/field that needs it — not tied to any specific field name. See `repeating-table-header.md` / `axreport-rdl-embedding.md`.
- **`<ColSpan>` is ALWAYS a sibling of `<Textbox>` inside `<CellContents>`, NEVER a child of `<Textbox>` itself** — the correct structure is `<CellContents><Textbox>...</Textbox><ColSpan>N</ColSpan></CellContents>`. Nesting `<ColSpan>` inside the `<Textbox>` (an easy mistake when building a full-width ColSpan row by copy-pasting a normal Textbox and appending `<ColSpan>` just before its closing tag) is well-formed XML and is NOT caught by Rules 1–12 — it passes straight through to `reportsc.exe`, which then fails with a hard deserialization error: `The element 'Textbox' ... has invalid child element 'ColSpan' ...`. This is now caught by Rule 16 of `self-validation-script.md` — never skip it after adding/editing any ColSpan row.
- **A D365 label referenced inside an RDL `<Value>` needs the `=Labels!` prefix, WITHOUT any manual quotes** — the correct AxReport source is `<Value>=Labels!@Module:LabelId</Value>` (no quotes at all — verified against OOB source, e.g. `<Value>=Labels!@SYS113617</Value>` in `QMSAQLInspectionReport.xml`). `reportsc.exe` adds the quotes itself during compilation, producing `="Labels!@Module:LabelId"` (exactly one pair of quotes) in the compiled `.rdl`. **Never pre-quote it in the source** (`<Value>="Labels!@Module:Id"</Value>`) — `reportsc.exe` will wrap it AGAIN, producing a doubled-quote result (`=""Labels!@Module:Id""`) that compiles cleanly (exit 0) but fails real SSRS deploy with `SoapException: ... contains a colon or a line terminator`. Rule 13 of `self-validation-script.md` checks the compiled output's quote count for every `Labels!` expression; do not skip it. See `axreport-rdl-embedding.md` / `common-errors.md`.
- **NEVER splice a `reportsc.exe`-compiled `.rdl` file back into AxReport `<Text>` as new source without first stripping any `Labels!` quote-wrapping it already picked up** — the compiled output already has ONE pair of quotes around every `Labels!@Module:Id`; feeding it back as source unmodified causes the NEXT compile to add a SECOND layer, silently regressing an already-fixed label into the double-quote deploy bug, even though that label control wasn't touched in this edit round. Always run a normalization pass (`-replace '="Labels!(@[^"]+)"', '=Labels!$1'`) on the `.rdl` content before splicing it into AxReport XML, every time — not just when editing label controls directly. Re-check Rule 13 after every recompile. See `axreport-rdl-embedding.md` / `common-errors.md`.
- **A long Textbox that concatenates multiple `Fields!` references with `&`/`+` and manual literal spaces to fake column alignment must be split into one Textbox pair (static label + data-bound value) per field** — never simulate multi-field alignment with padding spaces inside one expression; it only looks right for one specific data length and can't be independently resized/restyled. Give each split pair explicit `Left`/`Width` matching the real document layout. Rule 14 of `self-validation-script.md` flags (as a warning) any Textbox whose expression references `Fields!` 2+ times, prompting a review/split. This is a general rule for any long multi-field control — not tied to any specific field names. See `axreport-rdl-embedding.md` / `common-errors.md`.
- **No control's right edge (`Left + Width`) may exceed the printable page width** (`Page InteractiveWidth`/`PageWidth` minus `LeftMargin` minus `RightMargin`) — exceeding it causes SSRS to silently push the overflow onto an extra physical page for every printed row/page, which is invisible in an HTML preview and only shows up when actually printing/exporting to a paginated format (PDF/Word/printer). This applies to every `Textbox`/`Rectangle`/`Tablix`, in `PageHeader`, `Body`, and `PageFooter` alike. **Fix by shrinking other controls sharing that row/width — not by letting one control overflow** — e.g. reduce a label's `Width` or a column's `Width` so the row's total fits within the printable width, rather than leaving the last control's right edge past the margin. **This is a permanent, unconditional check — run Rule 15 of `self-validation-script.md` after EVERY RDL write/edit, not only when adding/resizing/splitting controls or working from a mockup image.** Rule 15 computes the printable width from `<Page>` and flags any control exceeding it; it must run on every edit — including a simple `Left`/`Width` coordinate change on existing controls (e.g. splitting one long concatenated control into several, or swapping two controls' positions, can inadvertently push the total width past the page if the new widths/offsets aren't budgeted against the original control's total width).
- **A clean X++ compile (`xppc.exe`) and DB sync are NOT proof the report Design compiled** — only `reportsc.exe` (see `reportsc-compile-verify.md`) actually compiles the embedded RDL into a deployable `.rdl`.
- **`reportsc.exe` fails silently** — always inspect the output `.rdl`'s byte size and `<Body>` content; never trust exit code alone.
- **Always confirm the RDL schema namespace your platform's `reportsc.exe` actually supports** by comparing against a known-good OOB report (e.g. `AssetBarcode`) before assuming `2016/01` vs `2010/01` — elements valid in one are not always valid in the other (e.g. `<ReportParametersLayout>`).
- **Validate structurally (`self-validation-script.md`) AND at compile time (`reportsc-compile-verify.md`) AND, for layout-heavy changes, at real-deploy time (`real-deploy-validation.md`)** — each catches a different class of error; none alone is sufficient.
