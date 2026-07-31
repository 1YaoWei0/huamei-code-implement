# Barcode Controls (BC C128 / Font Sizing / AX Field Binding)

Barcode textboxes are ordinary `<Textbox>` elements rendered with a **barcode font** installed on the report server/client (e.g. `BC C128 Medium` for Code 128). There is no special RDL element for "barcode" — it is 100% font-driven.

**Required structure** (mirror this for every barcode field):

```xml
<Textbox Name="[FieldName]Barcode">
  <Paragraphs>
    <Paragraph>
      <TextRuns>
        <TextRun>
          <Value>=Fields![FieldName].Value</Value>
          <Style>
            <FontFamily>BC C128 Medium</FontFamily>
            <FontSize>22pt</FontSize>
          </Style>
        </TextRun>
      </TextRuns>
      <Style />
    </Paragraph>
  </Paragraphs>
  <CustomProperties>
    <CustomProperty><Name>AXDataType</Name><Value><![CDATA[String]]></Value></CustomProperty>
    <CustomProperty><Name>AXEDTFormat</Name><Value><![CDATA[${objPrefix}[Name]Tmp.[FieldName]]]></Value></CustomProperty>
    <CustomProperty><Name>AXEDTTextAlign</Name><Value><![CDATA[${objPrefix}[Name]Tmp.[FieldName]]]></Value></CustomProperty>
    <CustomProperty><Name>AXEDTDirection</Name><Value><![CDATA[${objPrefix}[Name]Tmp.[FieldName]]]></Value></CustomProperty>
    <CustomProperty><Name>AXFieldName</Name><Value><![CDATA[[FieldName]]]></Value></CustomProperty>
  </CustomProperties>
  <Style>
    <FontFamily>BC C128 Medium</FontFamily>
    <FontSize>22pt</FontSize>
  </Style>
</Textbox>
```

> [!IMPORTANT]
> - Set `FontFamily`/`FontSize` **both** on the `TextRun`'s own `<Style>` AND the outer `<Textbox><Style>` — see `bold-font-styling.md`, the same "TextRun empty-Style" pitfall applies to barcode fonts too.
> - The `<CustomProperties>` block (`AXDataType`, `AXEDTFormat`, `AXEDTTextAlign`, `AXEDTDirection`, `AXFieldName`) is what D365's Report Designer writes automatically when you **drag a field from the dataset** onto the design surface. If a barcode textbox was hand-authored (typed expression instead of drag-drop), it will be missing this block — copy it from a known-good sibling barcode control (matching `AXFieldName` to the new field) so the control is recognized as a proper AX-bound field, not just a raw expression box.
> - The backing TempDB field's `ExtendedDataType` should be `BarCodeString` (or similar) to match the mockup/spec — verify in the `AxTable` before assuming the RDL is the only thing to change.
> - Size the barcode `FontSize` and the row/cell `Height`/`Width` to fit the control's grid box in the mockup — increase both together (e.g. 14pt/0.3in → 22pt/0.42in) rather than only the font, or the barcode will clip/overflow its cell.
> - **A barcode's box `Left`/`Width` positioning does NOT by itself reproduce a mockup that shows it flush-right (or centered) within its area** — RDL Textboxes default to left-aligned text, so a barcode box correctly placed on the right side of the header/footer will still render with its content hugging the LEFT edge of that box unless `<TextAlign>Right</TextAlign>` (or `Center`) is explicitly set on both the `Paragraph.Style` and the `Textbox.Style`. Always check the mockup for the barcode's alignment within its box, not just its box's page position — see the MANDATORY MOCKUP-FIDELITY RULE in `SKILL.md`.
