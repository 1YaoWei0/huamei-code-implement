# SIF Integration — Enum Extension Value and EDT

## Step 1 — Enum Extension Value

**File:** `Metadata\{Model}\{Model}\AxEnumExtension\sunIntIntegrationType.{Prefix}.xml`

This file already exists in the model. **Add** a new `<AxEnumValue>` entry inside
`<EnumValues>`. Do **not** recreate the file.

```xml
<AxEnumValue>
    <Name>{EnumValue}</Name>
    <Label>{EnumLabel}</Label>
</AxEnumValue>
```

> **Rule:** The `<Name>` must be unique across all enum values. The `<Label>` must reference
> a label key that exists in the label file, or be a literal string.

---

## Step 2 — EDT (Outbound Message ID)

**File:** `Metadata\{Model}\{Model}\AxEdt\{Prefix}{IntCode}OutboundMessageId.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxEdt xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}OutboundMessageId</Name>
    <Label>@{Model}:{LabelKeyForOutboundMsgId}</Label>
    <Extends>Num</Extends>
</AxEdt>
```

> **Rule:** The EDT must extend `Num` so it can be used as a number sequence reference.
