# SIF Entity — VS Project Registration

After creating all entity objects, register them in the VS project file.

---

## Step 7 — Register in VS Project

Add the four new objects to the `.rnrproj` project file:

```xml
<!-- Message table -->
<Content Include="AxTable\{Prefix}{IntCode}{EntityName}Message">
    <SubType>Content</SubType>
    <Name>{Prefix}{IntCode}{EntityName}Message</Name>
    <Link>Tables\{Prefix}{IntCode}{EntityName}Message</Link>
</Content>

<!-- Staging table -->
<Content Include="AxTable\{Prefix}{IntCode}{EntityName}Staging">
    <SubType>Content</SubType>
    <Name>{Prefix}{IntCode}{EntityName}Staging</Name>
    <Link>Tables\{Prefix}{IntCode}{EntityName}Staging</Link>
</Content>

<!-- Data entity view -->
<Content Include="AxDataEntityView\{Prefix}{IntCode}{EntityName}Entity">
    <SubType>Content</SubType>
    <Name>{Prefix}{IntCode}{EntityName}Entity</Name>
    <Link>Data Entity Views\{Prefix}{IntCode}{EntityName}Entity</Link>
</Content>

<!-- Entity implementation class -->
<Content Include="AxClass\{Prefix}{IntCode}Entity_{EntityName}">
    <SubType>Content</SubType>
    <Name>{Prefix}{IntCode}Entity_{EntityName}</Name>
    <Link>Classes\{Prefix}{IntCode}Entity_{EntityName}</Link>
</Content>
```

---

## Object Type → Link Folder Mapping

| Object Type | `Include` prefix | `Link` folder |
|-------------|------------------|---------------|
| Table | `AxTable\` | `Tables\` |
| Data Entity View | `AxDataEntityView\` | `Data Entity Views\` |
| Class | `AxClass\` | `Classes\` |
| Form | `AxForm\` | `Forms\` |
| Enum | `AxEnum\` | `Base Enums\` |
| EDT | `AxEdt\` | `Extended Data Types\` |
