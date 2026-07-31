# SIF Integration — Security Privileges

## Step 15 — Security Privileges

Create five privilege XML files. Replace `{LabelKeyXxx}` with appropriate label keys.

### EntitySetupMaintain
**File:** `Metadata\{Model}\{Model}\AxSecurityPrivilege\{Prefix}Int{IntCode}EntitySetupMaintain.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}EntitySetupMaintain</Name>
    <Label>@{Model}:{LabelKeyEntitySetupMaintain}</Label>
    <Permissions>
        <AxSecurityPermission i:type="AxSecurityMenuItemPermission">
            <MenuItemName>{Prefix}Int{IntCode}EntitySetup</MenuItemName>
            <MenuItemType>Display</MenuItemType>
            <Access>Correct</Access>
        </AxSecurityPermission>
    </Permissions>
</AxSecurityPrivilege>
```

### EntitySetupView
**File:** `Metadata\{Model}\{Model}\AxSecurityPrivilege\{Prefix}Int{IntCode}EntitySetupView.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}EntitySetupView</Name>
    <Label>@{Model}:{LabelKeyEntitySetupView}</Label>
    <Permissions>
        <AxSecurityPermission i:type="AxSecurityMenuItemPermission">
            <MenuItemName>{Prefix}Int{IntCode}EntitySetup</MenuItemName>
            <MenuItemType>Display</MenuItemType>
            <Access>View</Access>
        </AxSecurityPermission>
    </Permissions>
</AxSecurityPrivilege>
```

### MessageProcessingMaintain
**File:** `Metadata\{Model}\{Model}\AxSecurityPrivilege\{Prefix}Int{IntCode}MessageProcessingMaintain.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}Int{IntCode}MessageProcessingMaintain</Name>
    <Label>@{Model}:{LabelKeyMsgProcMaintain}</Label>
    <Permissions>
        <AxSecurityPermission i:type="AxSecurityMenuItemPermission">
            <MenuItemName>{Prefix}Int{IntCode}MessageProcessing</MenuItemName>
            <MenuItemType>Action</MenuItemType>
            <Access>Invoke</Access>
        </AxSecurityPermission>
    </Permissions>
</AxSecurityPrivilege>
```

### WorkspaceMaintain
**File:** `Metadata\{Model}\{Model}\AxSecurityPrivilege\{Prefix}{IntCode}IntegrationWorkspaceMaintain.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}IntegrationWorkspaceMaintain</Name>
    <Label>@{Model}:{LabelKeyWorkspaceMaintain}</Label>
    <Permissions>
        <AxSecurityPermission i:type="AxSecurityMenuItemPermission">
            <MenuItemName>{Prefix}{IntCode}IntegrationWorkspace</MenuItemName>
            <MenuItemType>Display</MenuItemType>
            <Access>Correct</Access>
        </AxSecurityPermission>
    </Permissions>
</AxSecurityPrivilege>
```

### WorkspaceView
**File:** `Metadata\{Model}\{Model}\AxSecurityPrivilege\{Prefix}{IntCode}IntegrationWorkspaceView.xml`

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxSecurityPrivilege xmlns:i="http://www.w3.org/2001/XMLSchema-instance">
    <Name>{Prefix}{IntCode}IntegrationWorkspaceView</Name>
    <Label>@{Model}:{LabelKeyWorkspaceView}</Label>
    <Permissions>
        <AxSecurityPermission i:type="AxSecurityMenuItemPermission">
            <MenuItemName>{Prefix}{IntCode}IntegrationWorkspace</MenuItemName>
            <MenuItemType>Display</MenuItemType>
            <Access>View</Access>
        </AxSecurityPermission>
    </Permissions>
</AxSecurityPrivilege>
```

> **Rule:** Each security privilege **must** have a label. Unlabeled privileges will be flagged in
> code reviews.
