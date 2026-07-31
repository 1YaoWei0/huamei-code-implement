# Eliminating Blank Pages — `ConsumeContainerWhitespace`

If dynamic content (growing Textboxes, hidden/visible rows, variable-height groups) leaves unused vertical space, SSRS can render extra blank pages during printing/PDF export. Fix with `ConsumeContainerWhitespace`.

> [!IMPORTANT] **Placement — this is a `<Report>`-level element, NOT a `<Body>` or `<Rectangle>` child**, even though it *affects* Body/Rectangle containers. Adding it under `<Body>` throws:
> `The element 'Body' has invalid child element 'ConsumeContainerWhitespace'`

Correct placement — direct child of `<Report>`, e.g. right after `<AutoRefresh>`:
```xml
<Report xmlns="http://schemas.microsoft.com/sqlserver/reporting/2016/01/reportdefinition" ...>
  <AutoRefresh>0</AutoRefresh>
  <ConsumeContainerWhitespace>true</ConsumeContainerWhitespace>
  <ReportSections>
    ...
```
Setting it to `true` removes extra whitespace in `Body` and `Rectangle` containers as their contents grow/shrink, preventing trailing blank pages — set this by default on every new report.
