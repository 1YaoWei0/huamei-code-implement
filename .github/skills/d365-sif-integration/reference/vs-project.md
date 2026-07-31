# SIF Integration — VS Project Registration

## Step 20 — VS Project Registration

Add every new object to the `.rnrproj` project file inside the `<ItemGroup>`:

```xml
<Content Include="AxClass\{ClassName}">
    <SubType>Content</SubType>
    <Name>{ClassName}</Name>
    <Link>Classes\{ClassName}</Link>
</Content>
```

Use the appropriate folder link for each object type:

| Object type | Link folder |
|-------------|-------------|
| AxClass | `Classes\` |
| AxTable | `Tables\` |
| AxEdt | `EDT Strings\` |
| AxEnumExtension | `Base Enum Extensions\` |
| AxFormExtension | `Form Extensions\` |
| AxMenuItemDisplay | `Display Menu Items\` |
| AxMenuItemAction | `Action Menu Items\` |
| AxQuery | `Composite Queries\` |
| AxSecurityPrivilege | `Security Privileges\` |
| AxTile | `Tiles\` |
| AxForm | `Forms\` |
