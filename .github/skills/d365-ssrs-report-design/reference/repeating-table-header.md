# Repeating the Table Header on Every Page (Single-Table Body)

> [!IMPORTANT] **Do this by default, even for a single-record-per-page report.** Don't wait until a
> report needs more than one record per page to separate the header row from the detail row — a
> report hand-authored with column-header labels and data-bound Textboxes as loose absolute-positioned
> siblings inside ONE shared `Rectangle`/`TablixCell` (rather than the two-row structure below) works
> visually for exactly one record, but is fragile: it can't correctly repeat the header if a future
> change allows multiple records per page, and it isn't real Tablix row structure. Always create the
> two-row structure described below as part of the initial design, not as a later fix.

When the report `Body` contains exactly one Tablix/Table and the column header labels are a **separate static `Rectangle`** sitting above it (a common hand-authored pattern), that header will print once at the top of the Body and will NOT repeat when the table spans multiple pages. To make it repeat:

**Step 1 — Move the header Rectangle inside the Tablix as its first row**, instead of leaving it as a sibling `ReportItems` entry in `Body`:
```xml
<Tablix Name="[Name]Tablix">
  <TablixBody>
    <TablixColumns>...</TablixColumns>
    <TablixRows>
      <TablixRow>                          <!-- NEW: header row, was a standalone Rectangle before -->
        <Height>0.25in</Height>
        <TablixCells>
          <TablixCell>
            <CellContents>
              <Rectangle Name="HeaderRowRect">...</Rectangle>
            </CellContents>
          </TablixCell>
        </TablixCells>
      </TablixRow>
      <TablixRow>...</TablixRow>            <!-- existing detail row(s) -->
    </TablixRows>
  </TablixBody>
```

**Step 2 — Add a matching static (non-grouped) sibling `TablixMember` as the FIRST member of `TablixRowHierarchy`**, before the group member, with all three properties set (order matters — see below):
```xml
<TablixRowHierarchy>
  <TablixMembers>
    <TablixMember>
      <KeepWithGroup>After</KeepWithGroup>
      <RepeatOnNewPage>true</RepeatOnNewPage>
      <KeepTogether>true</KeepTogether>
    </TablixMember>
    <TablixMember>
      <Group Name="[ExistingGroup]">...</Group>
      ...
    </TablixMember>
  </TablixMembers>
</TablixRowHierarchy>
```

**Step 3 — the `TablixColumnHierarchy` member has DIFFERENT, stricter rules** than the row hierarchy member (real SSRS deploy errors if violated — VS Designer XML validation does NOT catch either of these, only the live SSRS API does):
```xml
<TablixColumnHierarchy>
  <TablixMembers>
    <TablixMember>
      <KeepWithGroup>None</KeepWithGroup>       <!-- MUST be None — "After" throws a SOAP error -->
      <RepeatOnNewPage>false</RepeatOnNewPage>  <!-- MUST be false — "true" throws a SOAP error -->
      <KeepTogether>true</KeepTogether>          <!-- OK to be true, not restricted -->
    </TablixMember>
  </TablixMembers>
</TablixColumnHierarchy>
```
> Do **not** blindly copy the row hierarchy's `KeepWithGroup=After`/`RepeatOnNewPage=true` onto the column hierarchy member just because "it should match" — an ungrouped column member is required to declare it has no group relationship (`None`) and does not participate in row-based pagination (`false`).

> [!IMPORTANT] **If the table has more than one field, `<TablixColumnHierarchy>` needs one `<TablixMember />` PER REAL COLUMN, not just one.** Don't declare a single `<TablixColumn>` spanning the full width and fake the multi-field look with absolute `Left` offsets on sibling Textboxes inside one `TablixCell` — that is a single-column Tablix, not a real grid (see the per-field-per-column rule in `axreport-rdl-embedding.md`). Each field gets its own `<TablixColumn>` (width = that field's column width) and its own `<TablixCell>` in every row, and `<TablixColumnHierarchy>` must list exactly N empty `<TablixMember />` entries for N columns — matching the confirmed OOB pattern in `QMSDispensingTicket.Report.rdl`.

> [!IMPORTANT] **A full-width per-record extra line (e.g. a barcode row, or any single field that must span the entire row) is an additional `TablixRow` in the SAME detail group — not a new group, and not a Textbox squeezed into one of the field columns.** This is a general pattern, not tied to any specific field — apply it whenever a report needs a per-record row wider than one column. Nest it as another sibling leaf `<TablixMember />` inside the SAME detail `<Group>` parent member (`<TablixMembers><TablixMember/><TablixMember/><TablixMember/></TablixMembers>` under the group), and merge its row across all columns with `<ColSpan>N</ColSpan>` on the first `TablixCell` followed by N-1 empty `<TablixCell />` placeholders. This makes the full-width row repeat exactly once per record, immediately after that record's field-value row — confirmed-working OOB pattern: `QMSInventTestCorrectionV2.Report.rdl` (~line 6510).

**Step 4 — adjust the Tablix's own `Top`/`Height`** since the header row moved from being a separate `Body` item (occupying space before the Tablix) to being the Tablix's own first row (the Tablix now starts at `Top=0` and its `Height` grows by the header row's height).

**Property order inside `TablixMember`** (`KeepTogether`, `KeepWithGroup`, `RepeatOnNewPage` per the MS-RDL schema doc) is **not strictly enforced** by the local SSRS deploy validator in practice — both orderings passed real deployment tests — but keep them consistent for readability.
