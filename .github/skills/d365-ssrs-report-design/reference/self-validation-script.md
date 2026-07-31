# Mandatory Self-Validation Script (Run After Every RDL Write/Edit)

> **Scope note:** This script covers semantic/business-logic rules that plain XSD schema validation
> cannot express — geometry (Rule 10 overlap, Rule 15 page-width), `Globals!` placement rules
> (Rule 9), `Labels!` quoting (Rule 13), design-pattern heuristics (Rule 11 fake single-column,
> Rule 14 concatenated-Fields! warning), and a few structural conveniences (Rules 1-8, 12, 16).
> **Pure RDL schema/structural correctness (is this element valid here, in this order, with these
> children/attributes, per the real `ReportDefinition.xsd`) is now authoritatively covered by the
> sibling skill `d365-ssrs-rdl-schema-validate`** (`scripts/validate_rdl_schema.py`) — run **both**
> this script and that one after every RDL write/edit; neither alone is sufficient. Rule numbers
> below are unchanged from prior versions of this doc to avoid breaking other reference files that
> cite specific rule numbers (e.g. "Rule 16").


**MANDATORY SELF-VALIDATION — both modes**
After writing the RDL file, ALWAYS run this Python validation block immediately. Fix every ISSUE before proceeding.
A clean XML parse alone is NOT sufficient — SSRS deserialization enforces structural rules beyond well-formedness.

```python
import xml.etree.ElementTree as ET, sys
rdl_path = r'<rdlOut>'   # replace with actual path
rdl      = open(rdl_path, encoding='utf-8').read()
ns       = 'http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition'
issues   = []
try:
    root = ET.fromstring(rdl)
except ET.ParseError as e:
    print('FATAL XML PARSE ERROR:', e); sys.exit(1)
def tag(n): return '{%s}%s' % (ns, n)
# Rule 1: No empty <TablixMembers> containers
for tm in root.iter(tag('TablixMembers')):
    if len(list(tm)) == 0:
        issues.append('Empty <TablixMembers> — remove it from leaf TablixMember nodes')
# Rule 2: TablixRow count must equal leaf TablixMember count
def count_leaves(m):
    inner = m.find(tag('TablixMembers'))
    if inner is None: return 1
    return sum(count_leaves(c) for c in inner if c.tag == tag('TablixMember'))
for tablix in root.iter(tag('Tablix')):
    body = tablix.find(tag('TablixBody'))
    rows = len(list(body.find(tag('TablixRows')))) if body is not None else 0
    rh   = tablix.find(tag('TablixRowHierarchy'))
    outer = rh.find(tag('TablixMembers')) if rh is not None else None
    leaves = sum(count_leaves(m) for m in outer if m.tag == tag('TablixMember')) if outer else 0
    if rows != leaves:
        issues.append('Tablix [%s]: TablixRows=%d but leaf members=%d' % (tablix.get('Name','?'), rows, leaves))
# Rule 3: Every Textbox must have Paragraphs
for tb in root.iter(tag('Textbox')):
    if tb.find(tag('Paragraphs')) is None:
        issues.append('Textbox [%s] missing Paragraphs' % tb.get('Name'))
# Rule 4: PageFooter must be inside <Page>
for rs in root.iter(tag('ReportSection')):
    page = rs.find(tag('Page'))
    if page is None or page.find(tag('PageFooter')) is None:
        issues.append('PageFooter missing or not inside Page')
# Rule 5: No duplicate Textbox names
names = [tb.get('Name') for tb in root.iter(tag('Textbox'))]
dupes = set(n for n in names if names.count(n) > 1)
if dupes: issues.append('Duplicate Textbox names: ' + str(dupes))
# Rule 6: <Group> must use Name as XML attribute — <Group Name="..."> not <Group><Name>
for g in root.iter(tag('Group')):
    if g.get('Name') is None:
        issues.append('<Group> missing Name attribute — use <Group Name="GroupName"> not <Group><Name>')
# Rule 7: <PageBreak> must be a child of <Group>, NOT a direct child of <TablixMember>
for tm in root.iter(tag('TablixMember')):
    if tm.find(tag('PageBreak')) is not None:
        issues.append('<PageBreak> is direct child of <TablixMember> — move it inside <Group>')
# Rule 8: Static TablixMembers adjacent to a dynamic member must ALL share the same RepeatOnNewPage value
def check_rnp_siblings(members_el):
    members = [m for m in members_el if m.tag == tag('TablixMember')]
    rnp_vals = []
    for m in members:
        inner = m.find(tag('TablixMembers'))
        grp   = m.find(tag('Group'))
        if inner is not None:
            check_rnp_siblings(inner)
        elif grp is None:
            el = m.find(tag('RepeatOnNewPage'))
            rnp_vals.append(el.text.lower() if el is not None else 'false')
    if len(set(rnp_vals)) > 1:
        issues.append('Static TablixMembers have mixed RepeatOnNewPage values %s — all must match' % rnp_vals)
for tablix in root.iter(tag('Tablix')):
    rh = tablix.find(tag('TablixRowHierarchy'))
    if rh is not None:
        outer = rh.find(tag('TablixMembers'))
        if outer is not None: check_rnp_siblings(outer)
# Rule 9: Globals!PageNumber / Globals!TotalPages are ONLY legal inside PageHeader/PageFooter.
# Using them in a Body Textbox (e.g. copy-pasted into a Tablix header row) passes reportsc.exe
# compile AND well-formedness, but FAILS at real deploy with a SoapException from CreateReport —
# this is a deploy-time-only error, so it must be caught here, before deploy is even attempted.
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
                issues.append('Textbox [%s] uses Globals!PageNumber/TotalPages outside PageHeader/PageFooter — SSRS deploy will reject this with a SoapException even though it compiles fine' % tb.get('Name'))
# Rule 10: Sibling Textboxes that are absolutely positioned (Left/Top/Width/Height, all in inches)
# inside the SAME parent container must not overlap. Overlap does NOT cause a compile or deploy
# error — it silently renders one control's text on top of / clipped by another (seen in practice:
# a barcode Textbox overlapping a "Purchase order:" line Textbox). Catch it here since nothing else
# will ever flag it.
def to_inches(v):
    if v is None: return None
    v = v.strip()
    return float(v[:-2]) if v.endswith('in') else None
def direct_textbox_children(container):
    # Only direct sibling Textboxes of the same ReportItems container — nested containers (e.g. a
    # Tablix cell's own Rectangle) are checked independently, not cross-compared with outer siblings.
    items = container.find(tag('ReportItems'))
    if items is None: return []
    return [c for c in items if c.tag == tag('Textbox')]
def get_rect(tb):
    l = to_inches(tb.findtext(tag('Left')))
    t = to_inches(tb.findtext(tag('Top')))
    w = to_inches(tb.findtext(tag('Width')))
    h = to_inches(tb.findtext(tag('Height')))
    if None in (l, t, w, h): return None
    return (l, t, l + w, t + h)
def rects_overlap(a, b):
    return a[0] < b[2] and a[2] > b[0] and a[1] < b[3] and a[3] > b[1]
containers = list(root.iter(tag('Rectangle'))) + list(root.iter(tag('PageHeader'))) + list(root.iter(tag('PageFooter'))) + list(root.iter(tag('Body')))
for container in containers:
    boxes = [(tb.get('Name'), get_rect(tb)) for tb in direct_textbox_children(container)]
    boxes = [(n, r) for n, r in boxes if r is not None]
    for i in range(len(boxes)):
        for j in range(i+1, len(boxes)):
            if rects_overlap(boxes[i][1], boxes[j][1]):
                issues.append('Textbox [%s] overlaps Textbox [%s] — check Left/Top/Width/Height' % (boxes[i][0], boxes[j][0]))
# Rule 11: A Tablix with only ONE <TablixColumn> but whose row cells contain multiple sibling
# Textboxes at different non-zero Left offsets is the "fake multi-column" anti-pattern — it renders
# correctly by accident but is not a real column grid (no independent column resize/grouping).
for tablix in root.iter(tag('Tablix')):
    cols = tablix.find('%s/%s' % (tag('TablixBody'), tag('TablixColumns')))
    if cols is None: continue
    col_count = len(cols.findall(tag('TablixColumn')))
    if col_count != 1: continue
    for cell in tablix.iter(tag('TablixCell')):
        content = cell.find(tag('CellContents'))
        if content is None: continue
        lefts = set()
        for tb in content.iter(tag('Textbox')):
            l = to_inches(tb.findtext(tag('Left'))) or 0.0
            lefts.add(l)
        if len(lefts) > 1:
            issues.append('Tablix [%s] has only 1 TablixColumn but a cell holds Textboxes at %d different Left offsets — split into one real <TablixColumn> per field instead of absolute-positioning siblings in a shared column' % (tablix.get('Name'), len(lefts)))
            break
# Rule 12: A <ColSpan> cell's row must have exactly (TablixColumns count - 1) trailing empty
# <TablixCell /> placeholders, and the row's leaf TablixMember must be a sibling under the SAME
# Group as the detail row (checked manually — this script only verifies the TablixCells count,
# since row-hierarchy-to-row mapping by position can't be fully cross-checked via ElementTree alone).
for tablix in root.iter(tag('Tablix')):
    cols = tablix.find('%s/%s' % (tag('TablixBody'), tag('TablixColumns')))
    if cols is None: continue
    col_count = len(cols.findall(tag('TablixColumn')))
    if col_count < 2: continue
    for row in tablix.iter(tag('TablixRow')):
        cells_container = row.find(tag('TablixCells'))
        if cells_container is None: continue
        cells = cells_container.findall(tag('TablixCell'))
        if len(cells) != col_count:
            issues.append('Tablix [%s] row has %d TablixCells but %d TablixColumns are declared — every row must have exactly one TablixCell per column (use empty <TablixCell /> placeholders after a ColSpan cell)' % (tablix.get('Name'), len(cells), col_count))
for i in issues: print('ISSUE:', i)
if issues: sys.exit(1)
print('RDL validation passed (%d textboxes) ✓' % len(names))
```

```python
# Rule 16: <ColSpan> is NEVER a valid child of <Textbox>. It must appear as a direct sibling of
# the <Textbox> inside <CellContents> — i.e. <CellContents><Textbox>...</Textbox><ColSpan>N</ColSpan></CellContents>.
# Confirmed in production: putting <ColSpan> inside <Textbox> (a very easy typo when building the
# full-width barcode/note row by copy-pasting a normal Textbox and appending ColSpan before the
# closing tag) passes XML well-formedness AND the Rule 1-12 checks above (they don't look inside
# Textbox), but FAILS reportsc.exe with a hard deserialization error:
#   "Deserialization failed: The element 'Textbox' ... has invalid child element 'ColSpan' ...
#    List of possible elements expected: 'Style, ActionInfo, Top, Left, Height, Width, ZIndex,
#    Visibility, ToolTip, DocumentMapLabel, Bookmark, RepeatWith, CustomProperties, Paragraphs,
#    CanGrow, CanShrink, HideDuplicates, ToggleImage, UserSort, KeepTogether, DataElementName,
#    DataElementOutput, DataElementStyle' ..."
# This is a HARD FAILURE at reportsc.exe compile time (report does not compile at all, unlike the
# "empty Design" class of silent failures) — but it should never reach that stage; catch it here.
for cell in root.iter(tag('CellContents')):
    for tb in cell.findall(tag('Textbox')):
        if tb.find(tag('ColSpan')) is not None:
            issues.append('Textbox [%s] has <ColSpan> as a CHILD element — ColSpan must be a SIBLING of Textbox inside <CellContents>, not nested inside it: <CellContents><Textbox>...</Textbox><ColSpan>N</ColSpan></CellContents>' % tb.get('Name'))
for i in issues: print('ISSUE:', i)
if issues: sys.exit(1)
print('ColSpan placement check passed ✓')
```

```python
# Rule 13 (run against the COMPILED .rdl, i.e. after reportsc.exe, not the raw AxReport source):
# A Labels! expression must have EXACTLY one pair of quotes: ="Labels!@Module:LabelId". If the
# AxReport source was mistakenly pre-quoted (e.g. <Value>="Labels!@Module:Id"</Value> instead of
# the correct unquoted <Value>=Labels!@Module:Id</Value>), reportsc.exe wraps it AGAIN, producing
# a doubled-quote result (=""Labels!@Module:Id"") that is well-formed XML and compiles with exit 0,
# but fails real SSRS deploy with "SoapException: ... contains a colon or a line terminator" because
# the doubled quotes push the colon in @Module:Id outside any string literal. This is NOT caught by
# Rules 1-12 (they don't inspect Labels! quoting) and NOT caught by reportsc.exe's exit code — only
# a real deploy (or this check) catches it.
import re
bad_label_values = re.findall(r'<Value>[^<]*Labels![^<]*</Value>', rdl)
for v in bad_label_values:
    inner = v[len('<Value>'):-len('</Value>')]
    if inner.count('"') not in (0, 2):
        print('ISSUE: Malformed Labels! expression has %d quote characters (expected exactly 2): %s' % (inner.count('"'), v))
        sys.exit(1)
    if inner.count('""') > 0 or '=""' in inner:
        print('ISSUE: Double-quoted Labels! expression detected (source was likely pre-quoted before compile): %s' % v)
        sys.exit(1)
print('Labels! quoting check passed (%d label expressions) ✓' % len(bad_label_values))
```

```python
# Rule 14: A Textbox whose Value expression concatenates multiple Fields! references with & or +
# (a "long summary line" combining several Label:Value pairs into one Textbox, typically hand-padded
# with literal spaces to fake column alignment) should be split into one Textbox pair per field
# instead. This can't be auto-fixed, but it CAN be auto-flagged: count Fields! occurrences per
# TextRun Value; 2+ is a strong signal the control should be split (verify with the user/spec
# before splitting — a single combined expression is occasionally intentional, e.g. a computed
# total, so this rule reports a WARNING, not a hard failure).
for tb in root.iter(tag('Textbox')):
    for run in tb.iter(tag('TextRun')):
        val = run.findtext(tag('Value')) or ''
        field_refs = val.count('Fields!')
        if field_refs >= 2:
            print('WARNING: Textbox [%s] concatenates %d Fields! references in one expression (%s) — consider splitting into one Textbox per Label+Value pair instead of one long concatenated control' % (tb.get('Name'), field_refs, val[:80]))
```

```python
# Rule 15: No ReportItem's right edge (Left + Width) may exceed the printable page width
# (Page InteractiveWidth/PageWidth minus LeftMargin minus RightMargin). Exceeding it causes SSRS to
# push the overflow content onto a SECOND physical page per print-row (an unwanted horizontal wrap/
# extra blank-ish page for every row), which is NOT a compile or deploy error — it only shows up
# when the report is actually printed/exported to a paginated format (PDF/Word/printer), not in the
# HTML preview. Compute the printable width from <Page>, then check EVERY Textbox/Rectangle/Tablix's
# Left+Width (including inside PageHeader/PageFooter/Body/Tablix cells) against it.
def get_in(elem, name, default=None):
    v = elem.findtext(tag(name)) if elem is not None else None
    return to_inches(v) if v else default
page = root.find('.//%s' % tag('Page'))
page_width  = get_in(page, 'InteractiveWidth') or get_in(page, 'PageWidth') or 8.5
left_margin  = get_in(page, 'LeftMargin') or 0.0
right_margin = get_in(page, 'RightMargin') or 0.0
printable_width = round(page_width - left_margin - right_margin, 4)
print('Printable width: %.4fin (page %.4fin - margins %.4fin/%.4fin)' % (printable_width, page_width, left_margin, right_margin))
for elem in list(root.iter(tag('Textbox'))) + list(root.iter(tag('Rectangle'))) + list(root.iter(tag('Tablix'))):
    left  = to_inches(elem.findtext(tag('Left'))) or 0.0
    width = to_inches(elem.findtext(tag('Width')))
    if width is None: continue
    right_edge = round(left + width, 4)
    if right_edge > printable_width + 0.01:   # small tolerance for float rounding
        issues.append('%s [%s] right edge (%.4fin) exceeds printable page width (%.4fin) — will wrap/overflow onto an extra page when printed. Shrink this control or others sharing the row so the total fits, rather than letting it overflow.' % (elem.tag.split('}')[-1], elem.get('Name'), right_edge, printable_width))
for i in issues: print('ISSUE:', i)
if issues: sys.exit(1)
print('Page-width overflow check passed ✓')
```
```


> [!CRITICAL] A clean XML parse + the Python structural checks above are NECESSARY but NOT SUFFICIENT.
> They cannot detect the #1 real-world cause of a "Design is empty" report: **ReportsC.exe (the actual SSRS compiler) silently discards a malformed embedded <Text> RDL and replaces it with an empty default Body, with exit code 0 and zero errors/warnings.**
> Whenever you create OR edit an AxReport's embedded RDL, you MUST finish by running **eportsc-compile-verify.md** before telling the user the report design is done. Skipping this step is how "design为空" bugs ship.