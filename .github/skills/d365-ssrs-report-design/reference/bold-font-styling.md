# Bold / Font Styling — the "Empty TextRun Style" Pitfall

> [!CRITICAL] **This is the single most common reason a Bold/FontWeight/TextDecoration change "does nothing" even though the XML looks correct.**

A `Textbox` in SSRS 2016 RDL can carry style at **two levels**: the outer `<Textbox><Style>` and the inner `<TextRun><Style>`. If the `TextRun` declares its own `<Style />` — even an empty, self-closing one — **the renderer treats that as the complete style for the run and does NOT fall back to inherit from the parent `<Textbox><Style>`.** Any `FontWeight`, `FontSize`, `TextDecoration`, etc. set only at the Textbox level is silently ignored for that run.

**Broken (Bold set on Textbox, but TextRun's own empty `<Style />` wins — renders as NOT bold):**
```xml
<Textbox Name="ValCompanyName">
  <Paragraphs>
    <Paragraph>
      <TextRuns>
        <TextRun>
          <Value>=Fields!CompanyName.Value</Value>
          <Style />                      <!-- empty Style blocks inheritance -->
        </TextRun>
      </TextRuns>
      <Style />
    </Paragraph>
  </Paragraphs>
  <Style>
    <FontWeight>Bold</FontWeight>          <!-- has NO effect on the run above -->
  </Style>
</Textbox>
```

**Fixed (duplicate the style properties onto the TextRun's own Style):**
```xml
<Textbox Name="ValCompanyName">
  <Paragraphs>
    <Paragraph>
      <TextRuns>
        <TextRun>
          <Value>=Fields!CompanyName.Value</Value>
          <Style>
            <FontWeight>Bold</FontWeight>
            <TextDecoration>Underline</TextDecoration>
          </Style>
        </TextRun>
      </TextRuns>
      <Style />
    </Paragraph>
  </Paragraphs>
  <Style>
    <FontWeight>Bold</FontWeight>
    <TextDecoration>Underline</TextDecoration>
  </Style>
</Textbox>
```

**Rule of thumb:** Whenever you add/change `FontWeight`, `FontSize`, `FontFamily`, `Color`, or `TextDecoration` on a control, set it on **both** the `TextRun`'s `<Style>` and the `Textbox`'s outer `<Style>`. Never leave the TextRun's `<Style />` empty if the Textbox has styling that should apply to that run.

**How this was diagnosed:** Compare a control confirmed NOT working (style only on Textbox, empty `<Style />` on TextRun) against one confirmed working (style duplicated onto the TextRun) — e.g. a note textbox's bold second sentence worked because its `FontWeight` was written directly on the `TextRun`'s `Style`, while a company-name/title textbox did not render bold because their Bold only existed on the outer `Textbox` Style.

**When matching a mockup image for bold text:** identify every bold word/phrase visually (image font weight comparison), locate its Textbox, and apply the fix pattern above to each one — don't assume Textbox-level style alone is sufficient.
