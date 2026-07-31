# Test-RdlStructure.ps1
#
# MANDATORY SELF-VALIDATION — PowerShell implementation.
#
# Why this file exists: the mandatory self-validation logic documented in self-validation-script.md
# was written as a Python snippet. Many CHE/dev-box environments in practice have NEITHER Python NOR
# Node.js available (`python`/`node` both resolve to "not found" from PowerShell), which means that
# Python snippet was never actually executed as written — every check had to be manually/partially
# re-derived ad hoc, and at least one real bug (ColSpan nested as a child of Textbox instead of a
# sibling in CellContents) shipped past validation and was only caught by reportsc.exe's hard
# compile error. This script is a native PowerShell implementation of the SAME rules, runnable in
# any environment with PowerShell 5+ (no external runtime dependency), so "run the mandatory
# self-validation" is always a real, executable step — never skipped for lack of a runtime.
#
# Usage:
#   .\Test-RdlStructure.ps1 -RdlPath "C:\path\to\MyReport.Report.rdl"
#   .\Test-RdlStructure.ps1 -RdlPath "..." -RequirePageFooter   # only if the report must have one
#
# Exit code 0 = all checks passed. Exit code 1 = one or more ISSUEs found (printed to stdout).

param(
    [Parameter(Mandatory = $true)]
    [string]$RdlPath,

    # Most reports should have a PageFooter (e.g. "Page X of Y"), but it is legitimately optional —
    # only pass this switch if the specific report's requirements mandate one.
    [switch]$RequirePageFooter
)

$ErrorActionPreference = 'Stop'

if (-not (Test-Path $RdlPath)) {
    Write-Error "RDL file not found: $RdlPath"
    exit 1
}

[xml]$xml = Get-Content -Raw -Path $RdlPath -Encoding UTF8
$rawText = Get-Content -Raw -Path $RdlPath

$ns = New-Object System.Xml.XmlNamespaceManager($xml.NameTable)
$ns.AddNamespace('r', 'http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition')

$issues = @()

function Count-Leaves($member, $ns) {
    $inner = $member.SelectSingleNode('r:TablixMembers', $ns)
    if (-not $inner) { return 1 }
    $children = $inner.SelectNodes('r:TablixMember', $ns)
    $total = 0
    foreach ($c in $children) { $total += Count-Leaves $c $ns }
    return $total
}

function To-Inches($v) {
    if (-not $v) { return $null }
    $v = $v.Trim()
    if ($v.EndsWith('in')) { return [double]($v.Substring(0, $v.Length - 2)) }
    return $null
}

# ---------------------------------------------------------------------------
# Rule 1: no empty <TablixMembers> containers (leaf members must omit the tag entirely)
# ---------------------------------------------------------------------------
foreach ($tm in $xml.SelectNodes('//r:TablixMembers', $ns)) {
    if ($tm.ChildNodes.Count -eq 0) { $issues += "Empty <TablixMembers> found — omit the tag entirely from leaf TablixMember nodes" }
}

# ---------------------------------------------------------------------------
# Rule 2: TablixRows count must equal leaf TablixMember count (per Tablix)
# ---------------------------------------------------------------------------
$tablixes = $xml.SelectNodes('//r:Tablix', $ns)
foreach ($tablix in $tablixes) {
    $body = $tablix.SelectSingleNode('r:TablixBody', $ns)
    $rows = 0
    if ($body) {
        $rowsNode = $body.SelectSingleNode('r:TablixRows', $ns)
        if ($rowsNode) { $rows = $rowsNode.SelectNodes('r:TablixRow', $ns).Count }
    }
    $rh = $tablix.SelectSingleNode('r:TablixRowHierarchy', $ns)
    $leaves = 0
    if ($rh) {
        $outer = $rh.SelectSingleNode('r:TablixMembers', $ns)
        if ($outer) {
            foreach ($m in $outer.SelectNodes('r:TablixMember', $ns)) { $leaves += Count-Leaves $m $ns }
        }
    }
    if ($rows -ne $leaves) { $issues += "Tablix [$($tablix.Name)]: TablixRows=$rows but leaf members=$leaves — every physical row needs exactly one leaf TablixMember" }
}

# ---------------------------------------------------------------------------
# Rule 3: every Textbox must have Paragraphs
# ---------------------------------------------------------------------------
$textboxes = $xml.SelectNodes('//r:Textbox', $ns)
foreach ($tb in $textboxes) {
    if (-not $tb.SelectSingleNode('r:Paragraphs', $ns)) {
        $issues += "Textbox [$($tb.Name)] missing <Paragraphs>"
    }
}

# ---------------------------------------------------------------------------
# Rule 4: PageFooter inside Page (only enforced if -RequirePageFooter passed)
# ---------------------------------------------------------------------------
if ($RequirePageFooter) {
    foreach ($rs in $xml.SelectNodes('//r:ReportSection', $ns)) {
        $page = $rs.SelectSingleNode('r:Page', $ns)
        if (-not $page -or -not $page.SelectSingleNode('r:PageFooter', $ns)) {
            $issues += "PageFooter missing or not inside Page (required by -RequirePageFooter)"
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 5: no duplicate Textbox names across the ENTIRE report
# ---------------------------------------------------------------------------
$names = $textboxes | ForEach-Object { $_.Name }
$dupes = $names | Group-Object | Where-Object { $_.Count -gt 1 } | ForEach-Object { $_.Name }
if ($dupes) { $issues += "Duplicate Textbox names (must be unique across the WHOLE report): $($dupes -join ', ')" }

# ---------------------------------------------------------------------------
# Rule 6: <Group> must carry Name as an XML ATTRIBUTE, not a child element
# ---------------------------------------------------------------------------
foreach ($g in $xml.SelectNodes('//r:Group', $ns)) {
    if (-not $g.Attributes['Name']) { $issues += "<Group> missing Name attribute — use <Group Name=`"...`"> not <Group><Name>" }
}

# ---------------------------------------------------------------------------
# Rule 7: <PageBreak> must be inside <Group>, never a direct child of <TablixMember>
# ---------------------------------------------------------------------------
foreach ($tm in $xml.SelectNodes('//r:TablixMember', $ns)) {
    if ($tm.SelectSingleNode('r:PageBreak', $ns)) { $issues += "<PageBreak> is a direct child of <TablixMember> — move it inside <Group>" }
}

# ---------------------------------------------------------------------------
# Rule 8: static TablixMembers adjacent to a dynamic member must share RepeatOnNewPage
# ---------------------------------------------------------------------------
function Check-RnpSiblings($membersNode, $ns) {
    $members = $membersNode.SelectNodes('r:TablixMember', $ns)
    $rnpVals = @()
    foreach ($m in $members) {
        $inner = $m.SelectSingleNode('r:TablixMembers', $ns)
        $grp = $m.SelectSingleNode('r:Group', $ns)
        if ($inner) {
            Check-RnpSiblings $inner $ns
        } elseif (-not $grp) {
            $rnp = $m.SelectSingleNode('r:RepeatOnNewPage', $ns)
            $rnpVals += if ($rnp) { $rnp.InnerText.ToLower() } else { 'false' }
        }
    }
    if (($rnpVals | Select-Object -Unique).Count -gt 1) {
        $script:issues += "Static TablixMembers have mixed RepeatOnNewPage values ($($rnpVals -join ',')) — all must match"
    }
}
foreach ($tablix in $tablixes) {
    $rh = $tablix.SelectSingleNode('r:TablixRowHierarchy', $ns)
    if ($rh) {
        $outer = $rh.SelectSingleNode('r:TablixMembers', $ns)
        if ($outer) { Check-RnpSiblings $outer $ns }
    }
}

# ---------------------------------------------------------------------------
# Rule 9: Globals!PageNumber / Globals!TotalPages only legal inside PageHeader/PageFooter
# ---------------------------------------------------------------------------
foreach ($tb in $textboxes) {
    foreach ($v in $tb.SelectNodes('.//r:Value', $ns)) {
        if ($v.InnerText -match 'Globals!PageNumber|Globals!TotalPages') {
            $anc = $tb
            $inHeaderFooter = $false
            while ($anc.ParentNode) {
                $anc = $anc.ParentNode
                if ($anc.LocalName -eq 'PageHeader' -or $anc.LocalName -eq 'PageFooter') { $inHeaderFooter = $true; break }
            }
            if (-not $inHeaderFooter) {
                $issues += "Textbox [$($tb.Name)] uses Globals!PageNumber/TotalPages outside PageHeader/PageFooter — deploy-time SoapException, not caught by reportsc.exe compile"
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 10: sibling absolutely-positioned Textboxes in the same container must not overlap
# ---------------------------------------------------------------------------
function Get-Rect($tb, $ns) {
    $l = To-Inches ($tb.SelectSingleNode('r:Left', $ns).InnerText)
    $t = To-Inches ($tb.SelectSingleNode('r:Top', $ns).InnerText)
    $w = To-Inches ($tb.SelectSingleNode('r:Width', $ns).InnerText)
    $h = To-Inches ($tb.SelectSingleNode('r:Height', $ns).InnerText)
    if ($null -eq $l -or $null -eq $t -or $null -eq $w -or $null -eq $h) { return $null }
    return @{ L = $l; T = $t; R = $l + $w; B = $t + $h }
}
function Rects-Overlap($a, $b) {
    return ($a.L -lt $b.R) -and ($a.R -gt $b.L) -and ($a.T -lt $b.B) -and ($a.B -gt $b.T)
}
$containerTags = @('Rectangle', 'PageHeader', 'PageFooter', 'Body')
foreach ($ctag in $containerTags) {
    foreach ($container in $xml.SelectNodes("//r:$ctag", $ns)) {
        $items = $container.SelectSingleNode('r:ReportItems', $ns)
        if (-not $items) { continue }
        $boxes = @()
        foreach ($tb in $items.SelectNodes('r:Textbox', $ns)) {
            $rect = Get-Rect $tb $ns
            if ($rect) { $boxes += @{ Name = $tb.Name; Rect = $rect } }
        }
        for ($i = 0; $i -lt $boxes.Count; $i++) {
            for ($j = $i + 1; $j -lt $boxes.Count; $j++) {
                if (Rects-Overlap $boxes[$i].Rect $boxes[$j].Rect) {
                    $issues += "Textbox [$($boxes[$i].Name)] overlaps Textbox [$($boxes[$j].Name)] — check Left/Top/Width/Height"
                }
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 11: a Tablix with only ONE TablixColumn but multiple Left-offset Textboxes in one cell
# is the "fake multi-column" anti-pattern
# ---------------------------------------------------------------------------
foreach ($tablix in $tablixes) {
    $cols = $tablix.SelectSingleNode('r:TablixBody/r:TablixColumns', $ns)
    if (-not $cols) { continue }
    $colCount = $cols.SelectNodes('r:TablixColumn', $ns).Count
    if ($colCount -ne 1) { continue }
    foreach ($cell in $tablix.SelectNodes('.//r:TablixCell', $ns)) {
        $content = $cell.SelectSingleNode('r:CellContents', $ns)
        if (-not $content) { continue }
        $lefts = @()
        foreach ($tb in $content.SelectNodes('.//r:Textbox', $ns)) {
            $l = To-Inches ($tb.SelectSingleNode('r:Left', $ns).InnerText)
            if ($null -ne $l) { $lefts += $l }
        }
        $uniqueLefts = $lefts | Select-Object -Unique
        if ($uniqueLefts.Count -gt 1) {
            $issues += "Tablix [$($tablix.Name)] has only 1 TablixColumn but a cell holds Textboxes at $($uniqueLefts.Count) different Left offsets — split into one real TablixColumn per field"
            break
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 12: a ColSpan row must have exactly (TablixColumns count) TablixCells total
# (real content cell + empty placeholder cells for the spanned columns)
# ---------------------------------------------------------------------------
foreach ($tablix in $tablixes) {
    $cols = $tablix.SelectSingleNode('r:TablixBody/r:TablixColumns', $ns)
    if (-not $cols) { continue }
    $colCount = $cols.SelectNodes('r:TablixColumn', $ns).Count
    if ($colCount -lt 2) { continue }
    foreach ($row in $tablix.SelectNodes('.//r:TablixRow', $ns)) {
        $cellsContainer = $row.SelectSingleNode('r:TablixCells', $ns)
        if (-not $cellsContainer) { continue }
        $cellCount = $cellsContainer.SelectNodes('r:TablixCell', $ns).Count
        if ($cellCount -ne $colCount) {
            $issues += "Tablix [$($tablix.Name)] row has $cellCount TablixCells but $colCount TablixColumns are declared — every row must have exactly one TablixCell per column (empty <TablixCell /> placeholders after a ColSpan cell)"
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 13: Labels! expression quoting — exactly 0 quotes in SOURCE (pre-reportsc.exe-compile),
# exactly 2 (one pair) in COMPILED output.
# ---------------------------------------------------------------------------
$labelMatches = [regex]::Matches($rawText, '<Value>[^<]*Labels![^<]*</Value>')
foreach ($m in $labelMatches) {
    $inner = $m.Value.Substring(7, $m.Value.Length - 7 - 8)
    $quoteCount = ($inner.ToCharArray() | Where-Object { $_ -eq '"' }).Count
    if ($quoteCount -eq 1 -or $quoteCount -gt 2) {
        $issues += "Malformed Labels! expression has $quoteCount quote characters (expected 0 pre-compile or exactly 2 post-compile): $($m.Value)"
    }
    if ($quoteCount -eq 4) {
        $issues += "Double-quoted Labels! expression detected (source was likely pre-quoted before compile): $($m.Value)"
    }
}

# ---------------------------------------------------------------------------
# Rule 14 (WARNING only): a Textbox concatenating 2+ Fields! references in one expression
# ---------------------------------------------------------------------------
$warnings = @()
foreach ($tb in $textboxes) {
    foreach ($run in $tb.SelectNodes('.//r:TextRun', $ns)) {
        $val = $run.SelectSingleNode('r:Value', $ns)
        if ($val) {
            $fieldRefs = ([regex]::Matches($val.InnerText, 'Fields!')).Count
            if ($fieldRefs -ge 2) {
                $warnings += "Textbox [$($tb.Name)] concatenates $fieldRefs Fields! references in one expression — consider splitting into one Textbox per Label+Value pair"
            }
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 15: no control's right edge may exceed the printable page width
# ---------------------------------------------------------------------------
$page = $xml.SelectSingleNode('//r:Page', $ns)
$pageWidth = 8.5
$leftMargin = 0.0
$rightMargin = 0.0
if ($page) {
    $iw = $page.SelectSingleNode('r:InteractiveWidth', $ns)
    $pw = $page.SelectSingleNode('r:PageWidth', $ns)
    if ($iw) { $pageWidth = To-Inches $iw.InnerText } elseif ($pw) { $pageWidth = To-Inches $pw.InnerText }
    $lm = $page.SelectSingleNode('r:LeftMargin', $ns)
    $rm = $page.SelectSingleNode('r:RightMargin', $ns)
    if ($lm) { $leftMargin = To-Inches $lm.InnerText }
    if ($rm) { $rightMargin = To-Inches $rm.InnerText }
}
$printableWidth = [math]::Round($pageWidth - $leftMargin - $rightMargin, 4)
Write-Output "Printable width: ${printableWidth}in (page ${pageWidth}in - margins ${leftMargin}in/${rightMargin}in)"
foreach ($ttag in @('Textbox', 'Rectangle', 'Tablix')) {
    foreach ($elem in $xml.SelectNodes("//r:$ttag", $ns)) {
        $leftNode = $elem.SelectSingleNode('r:Left', $ns)
        $widthNode = $elem.SelectSingleNode('r:Width', $ns)
        if (-not $widthNode) { continue }
        $left = if ($leftNode) { To-Inches $leftNode.InnerText } else { 0.0 }
        $width = To-Inches $widthNode.InnerText
        if ($null -eq $left -or $null -eq $width) { continue }
        $rightEdge = [math]::Round($left + $width, 4)
        if ($rightEdge -gt ($printableWidth + 0.01)) {
            $issues += "$ttag [$($elem.Name)] right edge (${rightEdge}in) exceeds printable page width (${printableWidth}in) — will wrap/overflow onto an extra page when printed"
        }
    }
}

# ---------------------------------------------------------------------------
# Rule 16: <ColSpan> must NEVER be a child of <Textbox> — only a sibling inside <CellContents>
# ---------------------------------------------------------------------------
# Confirmed in production: putting <ColSpan> inside <Textbox> (an easy mistake when building a
# full-width barcode/note row by copy-pasting a normal Textbox and appending ColSpan before its
# closing tag) is well-formed XML and passes every rule above (none of them look inside Textbox
# for this), but FAILS reportsc.exe with a hard deserialization error:
#   "Deserialization failed: The element 'Textbox' ... has invalid child element 'ColSpan' ..."
# This is a HARD compile failure (unlike the "empty Design" class of silent failures) — it should
# never reach reportsc.exe. Catch it here, every time.
foreach ($cell in $xml.SelectNodes('//r:CellContents', $ns)) {
    foreach ($tb in $cell.SelectNodes('r:Textbox', $ns)) {
        if ($tb.SelectSingleNode('r:ColSpan', $ns)) {
            $issues += "Textbox [$($tb.Name)] has <ColSpan> as a CHILD element — ColSpan must be a SIBLING of Textbox inside <CellContents>: <CellContents><Textbox>...</Textbox><ColSpan>N</ColSpan></CellContents>"
        }
    }
}

# ---------------------------------------------------------------------------
# Report results
# ---------------------------------------------------------------------------
Write-Output "Textboxes checked: $($textboxes.Count)"
Write-Output "Labels! expressions checked: $($labelMatches.Count)"

foreach ($w in $warnings) { Write-Output "WARNING: $w" }

if ($issues.Count -gt 0) {
    foreach ($i in $issues) { Write-Output "ISSUE: $i" }
    exit 1
}
Write-Output "RDL structural validation passed ($($textboxes.Count) textboxes, 16 rules) OK"
exit 0
