#!/usr/bin/env python3
"""
validate_rdl_schema.py — Authoritative XSD schema validation for D365 F&O SSRS report Designs.

Validates an RDL document (either a compiled .rdl file, or an AxReport .xml source file with the
RDL embedded as HTML-encoded text in its <Text> element) against the real SSRS ReportDefinition.xsd
schema bundled alongside this script.

This exists because hand-rolled structural checks (see the sibling `d365-ssrs-report-design` skill's
`self-validation-script.md`) can only catch rules someone thought to encode by hand. A genuine XSD
schema violation — for example `<SortExpressions>` nested as a child of `<Group>` instead of as a
sibling of `<Group>` within `<TablixMember>` — will pass every hand-coded rule check yet still fail
at real `reportsc.exe`/deploy time with a cryptic deserialization error. Validating directly against
the actual schema catches ANY such violation immediately and authoritatively, with no risk of missing
a rule nobody thought to hand-code.

Usage:
    python validate_rdl_schema.py <path-to-file.rdl-or-AxReport.xml> [--xsd <path-to-ReportDefinition.xsd>]

Exit codes:
    0  — the RDL is fully schema-valid
    1  — the RDL has one or more schema violations (details printed to stdout)
    2  — setup/usage error (missing file, missing dependency, could not extract RDL, etc.)
"""
from __future__ import annotations

import argparse
import html
import re
import sys
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent
DEFAULT_XSD_PATH = SCRIPT_DIR / "ReportDefinition.xsd"

# Namespace handling is fully dynamic (see main()): the XSD's own declared targetNamespace is read
# at runtime via xmlschema, and if the RDL being validated declares a DIFFERENT
# ".../reporting/<version>/reportdefinition" namespace, it is remapped to match the XSD's namespace
# for validation purposes only (the source file on disk is never modified). This avoids hardcoding
# an assumed schema version — the bundled ReportDefinition.xsd may be updated independently of this
# script, and different D365 platform builds' reportsc.exe may emit either the 2010/01 or 2016/01
# namespace, which are compatible supersets of one another for the elements D365 F&O actually emits.
REPORTDEFINITION_NAMESPACE_RE = re.compile(
    r"http://schemas\.microsoft\.com/sqlserver/reporting/\d{4}/\d{2}/reportdefinition"
)

TEXT_ELEMENT_RE = re.compile(r"<Text>(.*?)</Text>", re.DOTALL)


def extract_rdl_source(raw_text: str, file_path: Path) -> str:
    """
    Returns the raw RDL XML text to validate.

    If `raw_text` looks like an AxReport metadata XML (has an <AxReport> root and an embedded,
    HTML-encoded <Text> element containing the RDL), extract and HTML-decode that inner RDL.
    Otherwise, assume `raw_text` is already a raw .rdl file and return it unchanged.
    """
    stripped = raw_text.lstrip()
    looks_like_axreport = "<AxReport" in raw_text and "<Text>" in raw_text
    if not looks_like_axreport:
        return raw_text

    match = TEXT_ELEMENT_RE.search(raw_text)
    if not match:
        print(
            f"ERROR: '{file_path}' looks like an AxReport XML (has <AxReport>) but no "
            "<Text>...</Text> element was found to extract the embedded RDL from.",
            file=sys.stderr,
        )
        sys.exit(2)

    decoded = html.unescape(match.group(1))
    return decoded


def remap_namespace_for_validation(rdl_text: str, xsd_namespace: str) -> tuple[str, str | None]:
    """
    Returns (remapped_rdl_text, original_namespace_if_remapped).
    If the RDL declares a different '.../reporting/<version>/reportdefinition' namespace than the
    XSD's own targetNamespace, remap every occurrence to the XSD's namespace for validation only.
    """
    match = REPORTDEFINITION_NAMESPACE_RE.search(rdl_text)
    if not match:
        return rdl_text, None
    found_ns = match.group(0)
    if found_ns == xsd_namespace:
        return rdl_text, None
    remapped = rdl_text.replace(found_ns, xsd_namespace)
    return remapped, found_ns


def main() -> int:
    # Ensure non-ASCII characters (—, ✓, etc.) in our own diagnostic output never crash on a
    # Windows console using a legacy code page (e.g. cp1252) — force UTF-8 stdout/stderr.
    try:
        sys.stdout.reconfigure(encoding="utf-8")
        sys.stderr.reconfigure(encoding="utf-8")
    except AttributeError:
        pass  # Python < 3.7 fallback: leave default encoding as-is

    parser = argparse.ArgumentParser(
        description="Validate a D365 SSRS RDL (raw .rdl or embedded in an AxReport .xml) against "
        "the real ReportDefinition.xsd schema."
    )
    parser.add_argument(
        "rdl_path",
        help="Path to a compiled .rdl file, OR an AxReport metadata .xml file with the RDL embedded "
        "in its <Text> element.",
    )
    parser.add_argument(
        "--xsd",
        dest="xsd_path",
        default=str(DEFAULT_XSD_PATH),
        help=f"Path to ReportDefinition.xsd (default: bundled copy at {DEFAULT_XSD_PATH})",
    )
    args = parser.parse_args()

    rdl_path = Path(args.rdl_path)
    xsd_path = Path(args.xsd_path)

    if not rdl_path.is_file():
        print(f"ERROR: Input file not found: {rdl_path}", file=sys.stderr)
        return 2
    if not xsd_path.is_file():
        print(f"ERROR: XSD schema file not found: {xsd_path}", file=sys.stderr)
        return 2

    try:
        import xmlschema
    except ImportError:
        print(
            "ERROR: The 'xmlschema' package is not installed.\n"
            "Install it with:\n"
            f"    python -m pip install -r \"{SCRIPT_DIR / 'requirements.txt'}\"",
            file=sys.stderr,
        )
        return 2

    raw_text = rdl_path.read_text(encoding="utf-8")
    rdl_text = extract_rdl_source(raw_text, rdl_path)

    schema = xmlschema.XMLSchema(str(xsd_path))

    rdl_text, remapped_from = remap_namespace_for_validation(rdl_text, schema.target_namespace)
    if remapped_from:
        print(
            f"NOTE: Remapped namespace '{remapped_from}' -> '{schema.target_namespace}' for "
            "validation purposes only (compatible superset; the source file itself is not modified)."
        )

    try:
        errors = list(schema.iter_errors(rdl_text))
    except Exception as exc:  # xmlschema raises various XMLSchemaException subclasses on bad XML
        print(f"ERROR: '{rdl_path}' could not be parsed/validated: {exc}", file=sys.stderr)
        return 2

    if errors:
        print(f"SCHEMA VALIDATION FAILED — {len(errors)} violation(s) found in '{rdl_path}':\n")
        for i, err in enumerate(errors, start=1):
            location = f"line {err.sourceline}" if getattr(err, "sourceline", None) else "unknown location"
            path = getattr(err, "path", None) or "(root)"
            print(f"[{i}] {location} — path: {path}")
            print(f"    {err.reason or err.message}")
            print()
        return 1

    print(f"SCHEMA VALIDATION PASSED — '{rdl_path}' is fully valid against {xsd_path.name} ✓")
    return 0


if __name__ == "__main__":
    sys.exit(main())
