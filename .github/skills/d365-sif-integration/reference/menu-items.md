# SIF Integration — Menu Items

## Step 16 — Menu Items

### Entity Setup Display Menu Item
**File:** `Metadata\{Model}\{Model}\AxMenuItemDisplay\{Prefix}Int{IntCode}EntitySetup.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemDisplay xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}EntitySetup</Name>
    <EnumParameter>{EnumValue}</EnumParameter>
    <EnumTypeParameter>sunIntIntegrationType</EnumTypeParameter>
    <Label>@{Model}:{LabelKeyEntitySetup}</Label>
    <Object>sunIntEntitySetup</Object>
    <ObjectType>Form</ObjectType>
</AxMenuItemDisplay>
```

### Message Processing Action Menu Item
**File:** `Metadata\{Model}\{Model}\AxMenuItemAction\{Prefix}Int{IntCode}MessageProcessing.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemAction xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessing</Name>
    <Label>@{Model}:{LabelKeyMsgProcessing}</Label>
    <Object>{Prefix}Int{IntCode}MessageProcessingController</Object>
    <ObjectType>Class</ObjectType>
</AxMenuItemAction>
```

### Workspace Display Menu Item
**File:** `Metadata\{Model}\{Model}\AxMenuItemDisplay\{Prefix}{IntCode}IntegrationWorkspace.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxMenuItemDisplay xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}IntegrationWorkspace</Name>
    <Label>@{Model}:{LabelKeyWorkspace}</Label>
    <Object>{Prefix}{IntCode}IntegrationWorkspace</Object>
    <ObjectType>Form</ObjectType>
</AxMenuItemDisplay>
```
