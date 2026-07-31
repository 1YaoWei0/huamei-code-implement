---
name: d365-form-xml-authoring
description: Author pixel-perfect AxForm XML for Dynamics 365 Finance & Operations. Use when creating or editing form objects from scratch in source control. Covers all control types, design patterns, data sources, source code overrides, naming conventions, and critical XML rules that prevent metadata load and compile failures.
---

# D365 Form XML Authoring

Use this skill to produce correct, compile-ready `AxForm` XML. Every form must follow the structural rules below exactly — metadata load errors and compile failures almost always trace back to a missing attribute, wrong element order, or incorrect type annotation.

---

## Canonical Rules

1. File name must exactly match the `<Name>` element value (e.g., `SUNIntExternalServiceTable.xml`).
2. Always use the `xmlns="Microsoft.Dynamics.AX.Metadata.V6"` and `xmlns:i="http://www.w3.org/2001/XMLSchema-instance"` attributes on the root `<AxForm>` element.
3. All `<AxFormControl>` elements inside `<Controls>` blocks **must** carry `xmlns=""` and `i:type="Ax..."` attributes.
4. All typed controls **must** have `<FormControlExtension i:nil="true" />` — except QuickFilterControl, which uses an extension child element instead.
5. `<ComboBox>` controls require an `<Items />` closing tag (even if empty).
6. Data-bound control names follow the convention `{DataSourceName}_{FieldName}`.
7. Top-level element order inside `<AxForm>` must be: `<Name>` → `<SourceCode>` → `<DataSources>` → `<Design>` → `<Parts />`.
8. The `classDeclaration` method is always required in `<SourceCode><Methods>`.
9. Use label keys (`@SUN:LabelKey`) for all `<Caption>` and `<Text>` values — never hard-code strings in production forms.
10. Do not add fields to `<DataSources><AxFormDataSource><Fields>` that do not exist on the backing table.

---

## Top-Level XML Structure

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxForm xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns="Microsoft.Dynamics.AX.Metadata.V6">
    <Name>FormName</Name>
    <SourceCode>
        <!-- Methods, DataSources (overrides), DataControls, Members -->
    </SourceCode>
    <DataSources>
        <!-- AxFormDataSource entries -->
    </DataSources>
    <Design>
        <!-- Caption, Pattern, PatternVersion, Style, Controls -->
    </Design>
    <Parts />
</AxForm>
```

---

## SourceCode Section

The `<SourceCode>` block holds X++ method overrides for the form, its data sources, and its controls. All four child elements are required even if empty.

```xml
<SourceCode>
    <Methods xmlns="">
        <Method>
            <Name>classDeclaration</Name>
            <Source><![CDATA[
[Form]
public class FormName extends FormRun
{
}
]]></Source>
        </Method>
        <!-- Optional: additional form-level method overrides (init, close, etc.) -->
    </Methods>
    <DataSources xmlns="">
        <!-- Optional: data source method overrides -->
        <DataSource>
            <Name>DataSourceName</Name>
            <Methods>
                <Method>
                    <Name>init</Name>
                    <Source><![CDATA[
        public void init()
        {
            super();
            this.queryBuildDataSource().sortClear();
            this.queryBuildDataSource().addSortField(fieldNum(DataSourceName, RecId), SortOrder::Descending);
        }
]]></Source>
                </Method>
            </Methods>
            <Fields />
        </DataSource>
    </DataSources>
    <DataControls xmlns="">
        <!-- Optional: control method overrides (e.g., button clicked()) -->
        <Control>
            <Name>MyButton</Name>
            <Type>Button</Type>
            <Methods>
                <Method>
                    <Name>clicked</Name>
                    <Source><![CDATA[
        public void clicked()
        {
            // custom logic
            super();
        }
]]></Source>
                </Method>
            </Methods>
        </Control>
    </DataControls>
    <Members xmlns="" />
</SourceCode>
```

**Rules:**
- `classDeclaration` is always first in `<Methods>`.
- When there are no data source overrides, use `<DataSources xmlns="" />`.
- When there are no control overrides, use `<DataControls xmlns="" />`.
- When there are no class-level members, use `<Members xmlns="" />`.

---

## DataSources Section

Each data source maps one table to the form. Only explicitly list fields you want visible on the form — omitting a field hides it from the form's field list but the data is still available in code.

```xml
<DataSources>
    <AxFormDataSource xmlns="">
        <Name>MyTable</Name>
        <Table>MyTable</Table>
        <Fields>
            <AxFormDataSourceField>
                <DataField>FieldName1</DataField>
            </AxFormDataSourceField>
            <AxFormDataSourceField>
                <DataField>FieldName2</DataField>
            </AxFormDataSourceField>
        </Fields>
        <ReferencedDataSources />
        <DataSourceLinks />
        <DerivedDataSources />
    </AxFormDataSource>
</DataSources>
```

**Rules:**
- `<ReferencedDataSources />`, `<DataSourceLinks />`, and `<DerivedDataSources />` are always required (empty is fine).
- The `<Name>` of the data source must match the `<Table>` name for a primary (non-joined) data source.
- System fields like `RecId`, `DataAreaId`, `Partition`, `TableId`, `CreatedBy`, `CreatedDateTime`, `ModifiedBy`, `ModifiedDateTime` can be listed as needed.

---

## Design Section

The `<Design>` block defines the visual layout. Every element inside `<Controls>` must use `xmlns=""`.

```xml
<Design>
    <Caption xmlns="">@SUN:MyFormCaption</Caption>
    <Pattern xmlns="">SimpleList</Pattern>
    <PatternVersion xmlns="">1.1</PatternVersion>
    <Style xmlns="">SimpleList</Style>
    <Controls xmlns="">
        <!-- Control elements -->
    </Controls>
</Design>
```

### Design Patterns

| Pattern | Style | Use |
|---|---|---|
| `SimpleList` | `SimpleList` | Simple entity, < 10 fields per record; grid-only view |
| `SimpleListDetails` | `SimpleListDetails` | Medium entity; nav list + detail FastTabs |
| `Details` | `DetailsFormMaster` | Full details form with header + lines |
| `TableOfContents` | `TableOfContents` | Setup/parameters with loosely related sections |
| `Workspace` | `Workspace` | Activity-oriented overview |

---

## Control Types Reference

### Type → i:type Mapping

| Field Type | `i:type` | `<Type>` value |
|---|---|---|
| String / EDT string | `AxFormStringControl` | `String` |
| Integer | `AxFormIntegerControl` | `Integer` |
| Int64 / RecId | `AxFormInt64Control` | `Int64` |
| Real | `AxFormRealControl` | `Real` |
| Enum / ComboBox | `AxFormComboBoxControl` | `ComboBox` |
| CheckBox / NoYes | `AxFormCheckBoxControl` | `CheckBox` |
| Date | `AxFormDateControl` | `Date` |
| DateTime | `AxFormDateTimeControl` | `DateTime` |
| Button (custom code) | `AxFormButtonControl` | `Button` |
| MenuItemButton (Display) | `AxFormMenuFunctionButtonControl` | `MenuFunctionButton` |
| MenuItemButton (Action) | `AxFormMenuFunctionButtonControl` | `MenuFunctionButton` |
| Grid | `AxFormGridControl` | `Grid` |
| Group | `AxFormGroupControl` | `Group` |
| Tab | `AxFormTabControl` | `Tab` |
| TabPage | `AxFormTabPageControl` | `TabPage` |
| ActionPane | `AxFormActionPaneControl` | `ActionPane` |
| ActionPaneTab | `AxFormActionPaneTabControl` | `ActionPaneTab` |
| ButtonGroup | `AxFormButtonGroupControl` | `ButtonGroup` |

---

## Control XML Snippets

### Data-Bound String Field
```xml
<AxFormControl xmlns=""
    i:type="AxFormStringControl">
    <Name>MyTable_MyStringField</Name>
    <Type>String</Type>
    <FormControlExtension
        i:nil="true" />
    <DataField>MyStringField</DataField>
    <DataSource>MyTable</DataSource>
</AxFormControl>
```

### Data-Bound Enum (ComboBox)
```xml
<AxFormControl xmlns=""
    i:type="AxFormComboBoxControl">
    <Name>MyTable_MyEnumField</Name>
    <Type>ComboBox</Type>
    <FormControlExtension
        i:nil="true" />
    <DataField>MyEnumField</DataField>
    <DataSource>MyTable</DataSource>
    <Items />
</AxFormControl>
```
> `<Items />` is required on every ComboBox — omitting it causes a metadata load error.

### Data-Bound CheckBox
```xml
<AxFormControl xmlns=""
    i:type="AxFormCheckBoxControl">
    <Name>MyTable_MyNoYesField</Name>
    <Type>CheckBox</Type>
    <FormControlExtension
        i:nil="true" />
    <DataField>MyNoYesField</DataField>
    <DataSource>MyTable</DataSource>
</AxFormControl>
```

### Data-Bound DateTime
```xml
<AxFormControl xmlns=""
    i:type="AxFormDateTimeControl">
    <Name>MyTable_CreatedDateTime</Name>
    <Type>DateTime</Type>
    <FormControlExtension
        i:nil="true" />
    <DataField>CreatedDateTime</DataField>
    <DataSource>MyTable</DataSource>
</AxFormControl>
```

### Data-Bound Int64
```xml
<AxFormControl xmlns=""
    i:type="AxFormInt64Control">
    <Name>MyTable_MyInt64Field</Name>
    <Type>Int64</Type>
    <FormControlExtension
        i:nil="true" />
    <DataField>MyInt64Field</DataField>
    <DataSource>MyTable</DataSource>
</AxFormControl>
```

### Custom Button (with clicked() override in DataControls)
```xml
<AxFormControl xmlns=""
    i:type="AxFormButtonControl">
    <Name>MyActionButton</Name>
    <Type>Button</Type>
    <FormControlExtension
        i:nil="true" />
    <Text>@SUN:MyButtonLabel</Text>
</AxFormControl>
```

### MenuFunctionButton — Display menu item
```xml
<AxFormControl xmlns=""
    i:type="AxFormMenuFunctionButtonControl">
    <Name>MyRelatedForm</Name>
    <Type>MenuFunctionButton</Type>
    <FormControlExtension
        i:nil="true" />
    <MenuItemName>MyRelatedForm</MenuItemName>
</AxFormControl>
```

### MenuFunctionButton — Action menu item
```xml
<AxFormControl xmlns=""
    i:type="AxFormMenuFunctionButtonControl">
    <Name>MyProcessor</Name>
    <Type>MenuFunctionButton</Type>
    <FormControlExtension
        i:nil="true" />
    <DataSource>MyTable</DataSource>
    <MenuItemName>MyProcessorActionMenuItem</MenuItemName>
    <MenuItemType>Action</MenuItemType>
    <Text>@SUN:MyProcessorLabel</Text>
</AxFormControl>
```
> `<MenuItemType>Action</MenuItemType>` is required for Action menu items. Display menu items omit this element.

### Grid (Tabular style)
```xml
<AxFormControl xmlns=""
    i:type="AxFormGridControl">
    <Name>Grid</Name>
    <Type>Grid</Type>
    <FormControlExtension
        i:nil="true" />
    <Controls>
        <!-- Data-bound field controls go here -->
    </Controls>
    <Style>Tabular</Style>
</AxFormControl>
```

### QuickFilterControl (boilerplate — always this exact structure)
```xml
<AxFormControl xmlns=""
    i:type="AxFormGroupControl">
    <Name>FilterGroup</Name>
    <Pattern>CustomAndQuickFilters</Pattern>
    <PatternVersion>1.1</PatternVersion>
    <Type>Group</Type>
    <WidthMode>SizeToAvailable</WidthMode>
    <FormControlExtension
        i:nil="true" />
    <Controls>
        <AxFormControl>
            <Name>QuickFilter</Name>
            <FormControlExtension>
                <Name>QuickFilterControl</Name>
                <ExtensionComponents />
                <ExtensionProperties>
                    <AxFormControlExtensionProperty>
                        <Name>targetControlName</Name>
                        <Type>String</Type>
                    </AxFormControlExtensionProperty>
                    <AxFormControlExtensionProperty>
                        <Name>placeholderText</Name>
                        <Type>String</Type>
                    </AxFormControlExtensionProperty>
                    <AxFormControlExtensionProperty>
                        <Name>defaultColumnName</Name>
                        <Type>String</Type>
                    </AxFormControlExtensionProperty>
                </ExtensionProperties>
            </FormControlExtension>
        </AxFormControl>
    </Controls>
    <ArrangeMethod>HorizontalLeft</ArrangeMethod>
    <FrameType>None</FrameType>
    <Style>CustomFilter</Style>
    <ViewEditMode>Edit</ViewEditMode>
</AxFormControl>
```
> The QuickFilter control does **not** use `i:type` or `<FormControlExtension i:nil="true" />` — it uses the extension child element pattern instead. This is the only exception to the standard control structure.

### ActionPane with Tabs and ButtonGroups
```xml
<AxFormControl xmlns=""
    i:type="AxFormActionPaneControl">
    <Name>ActionPane</Name>
    <Type>ActionPane</Type>
    <FormControlExtension
        i:nil="true" />
    <Controls>
        <AxFormControl xmlns=""
            i:type="AxFormActionPaneTabControl">
            <Name>GeneralTab</Name>
            <Type>ActionPaneTab</Type>
            <FormControlExtension
                i:nil="true" />
            <Controls>
                <AxFormControl xmlns=""
                    i:type="AxFormButtonGroupControl">
                    <Name>MaintainGroup</Name>
                    <Type>ButtonGroup</Type>
                    <FormControlExtension
                        i:nil="true" />
                    <Controls>
                        <!-- Button controls -->
                    </Controls>
                    <Caption>Maintain</Caption>
                </AxFormControl>
            </Controls>
            <Caption>General</Caption>
        </AxFormControl>
    </Controls>
</AxFormControl>
```

### Group with FastTab fields
```xml
<AxFormControl xmlns=""
    i:type="AxFormGroupControl">
    <Name>GeneralGroup</Name>
    <Type>Group</Type>
    <FormControlExtension
        i:nil="true" />
    <Controls>
        <!-- Field controls -->
    </Controls>
    <Caption>@SUN:General</Caption>
</AxFormControl>
```

---

## Complete SimpleList Form Sample

This is a full, compile-ready `SimpleList` form for a setup table. Use it as the baseline template.

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxForm xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns="Microsoft.Dynamics.AX.Metadata.V6">
	<Name>SUNMySetupTable</Name>
	<SourceCode>
		<Methods xmlns="">
			<Method>
				<Name>classDeclaration</Name>
				<Source><![CDATA[
[Form]
public class SUNMySetupTable extends FormRun
{
}
]]></Source>
			</Method>
		</Methods>
		<DataSources xmlns="">
			<DataSource>
				<Name>SUNMySetupTable</Name>
				<Methods>
					<Method>
						<Name>init</Name>
						<Source><![CDATA[
        public void init()
        {
            super();
            this.queryBuildDataSource().sortClear();
            this.queryBuildDataSource().addSortField(fieldNum(SUNMySetupTable, RecId), SortOrder::Descending);
        }
]]></Source>
					</Method>
				</Methods>
				<Fields />
			</DataSource>
		</DataSources>
		<DataControls xmlns="">
			<Control>
				<Name>ProcessButton</Name>
				<Type>Button</Type>
				<Methods>
					<Method>
						<Name>clicked</Name>
						<Source><![CDATA[
        public void clicked()
        {
            SUNMySetupTable.doSomething();
            super();
        }
]]></Source>
					</Method>
				</Methods>
			</Control>
		</DataControls>
		<Members xmlns="" />
	</SourceCode>
	<DataSources>
		<AxFormDataSource xmlns="">
			<Name>SUNMySetupTable</Name>
			<Table>SUNMySetupTable</Table>
			<Fields>
				<AxFormDataSourceField>
					<DataField>RecId</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNCode</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNDescription</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNStatus</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNIsActive</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>CreatedDateTime</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>CreatedBy</DataField>
				</AxFormDataSourceField>
			</Fields>
			<ReferencedDataSources />
			<DataSourceLinks />
			<DerivedDataSources />
		</AxFormDataSource>
	</DataSources>
	<Design>
		<Caption xmlns="">@SUN:SUNMySetupTable</Caption>
		<Pattern xmlns="">SimpleList</Pattern>
		<PatternVersion xmlns="">1.1</PatternVersion>
		<Style xmlns="">SimpleList</Style>
		<Controls xmlns="">
			<AxFormControl xmlns=""
				i:type="AxFormActionPaneControl">
				<Name>ActionPane</Name>
				<Type>ActionPane</Type>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl xmlns=""
						i:type="AxFormActionPaneTabControl">
						<Name>GeneralTab</Name>
						<Type>ActionPaneTab</Type>
						<FormControlExtension
							i:nil="true" />
						<Controls>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>MaintainGroup</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormButtonControl">
										<Name>ProcessButton</Name>
										<Type>Button</Type>
										<FormControlExtension
											i:nil="true" />
										<Text>@SUN:SUNProcess</Text>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>RelatedForm</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNRelatedForm</MenuItemName>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>RunProcessor</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<DataSource>SUNMySetupTable</DataSource>
										<MenuItemName>SUNMyProcessor</MenuItemName>
										<MenuItemType>Action</MenuItemType>
										<Text>@SUN:SUNRunProcessor</Text>
									</AxFormControl>
								</Controls>
								<Caption>Maintain</Caption>
							</AxFormControl>
						</Controls>
						<Caption>General</Caption>
					</AxFormControl>
				</Controls>
			</AxFormControl>
			<AxFormControl xmlns=""
				i:type="AxFormGroupControl">
				<Name>FilterGroup</Name>
				<Pattern>CustomAndQuickFilters</Pattern>
				<PatternVersion>1.1</PatternVersion>
				<Type>Group</Type>
				<WidthMode>SizeToAvailable</WidthMode>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl>
						<Name>QuickFilter</Name>
						<FormControlExtension>
							<Name>QuickFilterControl</Name>
							<ExtensionComponents />
							<ExtensionProperties>
								<AxFormControlExtensionProperty>
									<Name>targetControlName</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
								<AxFormControlExtensionProperty>
									<Name>placeholderText</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
								<AxFormControlExtensionProperty>
									<Name>defaultColumnName</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
							</ExtensionProperties>
						</FormControlExtension>
					</AxFormControl>
				</Controls>
				<ArrangeMethod>HorizontalLeft</ArrangeMethod>
				<FrameType>None</FrameType>
				<Style>CustomFilter</Style>
				<ViewEditMode>Edit</ViewEditMode>
			</AxFormControl>
			<AxFormControl xmlns=""
				i:type="AxFormGridControl">
				<Name>Grid</Name>
				<Type>Grid</Type>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl xmlns=""
						i:type="AxFormStringControl">
						<Name>SUNMySetupTable_SUNCode</Name>
						<Type>String</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNCode</DataField>
						<DataSource>SUNMySetupTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormStringControl">
						<Name>SUNMySetupTable_SUNDescription</Name>
						<Type>String</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNDescription</DataField>
						<DataSource>SUNMySetupTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormComboBoxControl">
						<Name>SUNMySetupTable_SUNStatus</Name>
						<Type>ComboBox</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNStatus</DataField>
						<DataSource>SUNMySetupTable</DataSource>
						<Items />
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormCheckBoxControl">
						<Name>SUNMySetupTable_SUNIsActive</Name>
						<Type>CheckBox</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNIsActive</DataField>
						<DataSource>SUNMySetupTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormDateTimeControl">
						<Name>SUNMySetupTable_CreatedDateTime</Name>
						<Type>DateTime</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>CreatedDateTime</DataField>
						<DataSource>SUNMySetupTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormStringControl">
						<Name>SUNMySetupTable_CreatedBy</Name>
						<Type>String</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>CreatedBy</DataField>
						<DataSource>SUNMySetupTable</DataSource>
					</AxFormControl>
				</Controls>
				<Style>Tabular</Style>
			</AxFormControl>
		</Controls>
	</Design>
	<Parts />
</AxForm>
```

---

## Advanced Pattern: Multiple Data Sources and Custom Buttons

Use this pattern when a form has:
- A primary table data source with a custom sort override
- Custom action buttons (with `clicked()` logic in `DataControls`)
- Multiple ActionPane tabs grouping buttons by integration/feature area
- MenuFunctionButton entries mixing Display and Action menu item types

### When to Use Multiple ActionPane Tabs

Use multiple `<AxFormActionPaneTabControl>` tabs when buttons fall into distinct functional areas. For example, a queue monitor form might have a **General** tab for standard maintenance actions and an **Integrations** tab for processor-specific buttons grouped by integration (York, Hubspot, Latitude, etc.).

### SourceCode — Button click overrides in DataControls

Each custom `Button` control that has logic must have a matching entry in `<DataControls>`. The control `<Name>` must exactly match the name used in the Design `<Controls>` block.

```xml
<DataControls xmlns="">
    <Control>
        <Name>PeekJSON</Name>
        <Type>Button</Type>
        <Methods>
            <Method>
                <Name>clicked</Name>
                <Source><![CDATA[
        public void clicked()
        {
            SUNIntOutboundQueueTable.downloadMessage();
            super();
        }
]]></Source>
            </Method>
        </Methods>
    </Control>
    <Control>
        <Name>ForceSend</Name>
        <Type>Button</Type>
        <Methods>
            <Method>
                <Name>clicked</Name>
                <Source><![CDATA[
        public void clicked()
        {
            SUNIntOutboundQueueTable.integrateQueue();
            super();
        }
]]></Source>
            </Method>
        </Methods>
    </Control>
</DataControls>
```

> Always call `super()` **last** in `clicked()` — custom logic runs first, then the framework processes the button state.

### Multiple ActionPane Tabs — XML Structure

```xml
<AxFormControl xmlns=""
    i:type="AxFormActionPaneControl">
    <Name>FormActionPaneControl1</Name>
    <Type>ActionPane</Type>
    <FormControlExtension
        i:nil="true" />
    <Controls>
        <!-- Tab 1: General maintenance actions -->
        <AxFormControl xmlns=""
            i:type="AxFormActionPaneTabControl">
            <Name>GeneralTab</Name>
            <Type>ActionPaneTab</Type>
            <FormControlExtension
                i:nil="true" />
            <Controls>
                <AxFormControl xmlns=""
                    i:type="AxFormButtonGroupControl">
                    <Name>General</Name>
                    <Type>ButtonGroup</Type>
                    <FormControlExtension
                        i:nil="true" />
                    <Controls>
                        <!-- Display menu item buttons (no MenuItemType needed) -->
                        <AxFormControl xmlns=""
                            i:type="AxFormMenuFunctionButtonControl">
                            <Name>ErrorTable</Name>
                            <Type>MenuFunctionButton</Type>
                            <FormControlExtension
                                i:nil="true" />
                            <MenuItemName>SUNIntOutboundQueueErrorTable</MenuItemName>
                        </AxFormControl>
                    </Controls>
                    <Caption>General</Caption>
                </AxFormControl>
                <AxFormControl xmlns=""
                    i:type="AxFormButtonGroupControl">
                    <Name>Maintain</Name>
                    <Type>ButtonGroup</Type>
                    <FormControlExtension
                        i:nil="true" />
                    <Controls>
                        <!-- Custom Button — requires clicked() in DataControls -->
                        <AxFormControl xmlns=""
                            i:type="AxFormButtonControl">
                            <Name>PeekJSON</Name>
                            <Type>Button</Type>
                            <FormControlExtension
                                i:nil="true" />
                            <Text>@SUN:SUNPeekMessage</Text>
                        </AxFormControl>
                        <!-- Action menu item — requires MenuItemType -->
                        <AxFormControl xmlns=""
                            i:type="AxFormMenuFunctionButtonControl">
                            <Name>SUNIntQueueReset</Name>
                            <Type>MenuFunctionButton</Type>
                            <FormControlExtension
                                i:nil="true" />
                            <DataSource>SUNIntOutboundQueueTable</DataSource>
                            <MenuItemName>SUNIntQueueReset</MenuItemName>
                            <MenuItemType>Action</MenuItemType>
                            <Text>@SUN:SUNIntQueueReset</Text>
                        </AxFormControl>
                    </Controls>
                    <Caption>Maintain</Caption>
                </AxFormControl>
            </Controls>
            <Caption>General</Caption>
        </AxFormControl>

        <!-- Tab 2: Feature/integration-grouped buttons -->
        <AxFormControl xmlns=""
            i:type="AxFormActionPaneTabControl">
            <Name>IntegrationsTab</Name>
            <Type>ActionPaneTab</Type>
            <FormControlExtension
                i:nil="true" />
            <Controls>
                <AxFormControl xmlns=""
                    i:type="AxFormButtonGroupControl">
                    <Name>Hubspot</Name>
                    <Type>ButtonGroup</Type>
                    <FormControlExtension
                        i:nil="true" />
                    <Controls>
                        <AxFormControl xmlns=""
                            i:type="AxFormMenuFunctionButtonControl">
                            <Name>SUNIntHubspotOrderConfirmationEmailProcessor</Name>
                            <Type>MenuFunctionButton</Type>
                            <FormControlExtension
                                i:nil="true" />
                            <MenuItemName>SUNIntHubspotOrderConfirmationEmailProcessor</MenuItemName>
                            <MenuItemType>Action</MenuItemType>
                        </AxFormControl>
                    </Controls>
                    <Caption>Hubspot</Caption>
                </AxFormControl>
            </Controls>
            <Caption>Integrations</Caption>
        </AxFormControl>
    </Controls>
</AxFormControl>
```

### Key Rules for Multiple Tabs and Buttons

| Rule | Detail |
|---|---|
| `<MenuItemType>Action</MenuItemType>` | Required for `Action` menu items; omit entirely for `Display` menu items |
| `<DataSource>` on MenuFunctionButton | Include when the button should pass the current record context to the called action |
| Custom `Button` vs `MenuFunctionButton` | Use `Button` when you need X++ `clicked()` logic; use `MenuFunctionButton` when invoking an existing menu item directly |
| ButtonGroup `<Caption>` position | `<Caption>` goes **after** `<Controls>` closing tag, not before |
| ActionPaneTab `<Caption>` position | Same — `<Caption>` after `</Controls>` |
| Max buttons per ButtonGroup | 1–8; more than 8 should be split into a second group |

---

## Complete Multi-Button / Multi-Tab Form Sample (SUNIntOutboundQueueTable)

This is a real production form from the SUN codebase. It demonstrates: a data source with custom sort, two custom button overrides, two ActionPane tabs with multiple ButtonGroups, and a standard SimpleList grid.

```xml
<?xml version="1.0" encoding="utf-8"?>
<AxForm xmlns:i="http://www.w3.org/2001/XMLSchema-instance" xmlns="Microsoft.Dynamics.AX.Metadata.V6">
	<Name>SUNIntOutboundQueueTable</Name>
	<SourceCode>
		<Methods xmlns="">
			<Method>
				<Name>classDeclaration</Name>
				<Source><![CDATA[
[Form]
public class SUNINTOutboundQueueTable extends FormRun
{
}
]]></Source>
			</Method>
		</Methods>
		<DataSources xmlns="">
			<DataSource>
				<Name>SUNIntOutboundQueueTable</Name>
				<Methods>
					<Method>
						<Name>init</Name>
						<Source><![CDATA[
        public void init()
        {
            super();
            this.queryBuildDataSource().sortClear();
            this.queryBuildDataSource().addSortField(fieldNum(SUNINTOutboundQueueTable, RecId), SortOrder::Descending);
        }
]]></Source>
					</Method>
				</Methods>
				<Fields />
			</DataSource>
		</DataSources>
		<DataControls xmlns="">
			<Control>
				<Name>PeekJSON</Name>
				<Type>Button</Type>
				<Methods>
					<Method>
						<Name>clicked</Name>
						<Source><![CDATA[
        public void clicked()
        {
            SUNIntOutboundQueueTable.downloadMessage();
            super();
        }
]]></Source>
					</Method>
				</Methods>
			</Control>
			<Control>
				<Name>ForceSend</Name>
				<Type>Button</Type>
				<Methods>
					<Method>
						<Name>clicked</Name>
						<Source><![CDATA[
        public void clicked()
        {
            SUNIntOutboundQueueTable.integrateQueue();
            super();
        }
]]></Source>
					</Method>
				</Methods>
			</Control>
		</DataControls>
		<Members xmlns="" />
	</SourceCode>
	<DataSources>
		<AxFormDataSource xmlns="">
			<Name>SUNIntOutboundQueueTable</Name>
			<Table>SUNIntOutboundQueueTable</Table>
			<Fields>
				<AxFormDataSourceField>
					<DataField>CreatedBy</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>CreatedDateTime</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNIntEventType</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNIntPrimaryReference</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNIntQueueType</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>SUNRecordStatus</DataField>
				</AxFormDataSourceField>
				<AxFormDataSourceField>
					<DataField>RecId</DataField>
				</AxFormDataSourceField>
			</Fields>
			<ReferencedDataSources />
			<DataSourceLinks />
			<DerivedDataSources />
		</AxFormDataSource>
	</DataSources>
	<Design>
		<Caption xmlns="">@SUN:SUNIntOutboundQueueTable</Caption>
		<Pattern xmlns="">SimpleList</Pattern>
		<PatternVersion xmlns="">1.1</PatternVersion>
		<Style xmlns="">SimpleList</Style>
		<Controls xmlns="">
			<AxFormControl xmlns=""
				i:type="AxFormActionPaneControl">
				<Name>FormActionPaneControl1</Name>
				<Type>ActionPane</Type>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl xmlns=""
						i:type="AxFormActionPaneTabControl">
						<Name>GeneralTab</Name>
						<Type>ActionPaneTab</Type>
						<FormControlExtension
							i:nil="true" />
						<Controls>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>General</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntOutboundQueueErrorTable</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntOutboundQueueErrorTable</MenuItemName>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntOutboundRequestHistoryTable</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntOutboundRequestHistoryTable</MenuItemName>
									</AxFormControl>
								</Controls>
								<Caption>General</Caption>
							</AxFormControl>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>Maintain</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormButtonControl">
										<Name>PeekJSON</Name>
										<Type>Button</Type>
										<FormControlExtension
											i:nil="true" />
										<Text>@SUN:SUNPeekMessage</Text>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormButtonControl">
										<Name>ForceSend</Name>
										<Type>Button</Type>
										<FormControlExtension
											i:nil="true" />
										<Text>@SUN:SUNForceSend</Text>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntQueueReset</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<DataSource>SUNIntOutboundQueueTable</DataSource>
										<MenuItemName>SUNIntQueueReset</MenuItemName>
										<MenuItemType>Action</MenuItemType>
										<Text>@SUN:SUNIntQueueReset</Text>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntOutboundQueueLine</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<DataSource>SUNIntOutboundQueueTable</DataSource>
										<MenuItemName>SUNIntOutboundQueueLine</MenuItemName>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNRecordPurge_outboundQueue</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<DataSource>SUNIntOutboundQueueTable</DataSource>
										<MenuItemName>SUNRecordPurge_outboundQueue</MenuItemName>
										<MenuItemType>Action</MenuItemType>
										<Text>@SUN:SUNRecordPurge</Text>
									</AxFormControl>
								</Controls>
								<Caption>Maintain</Caption>
							</AxFormControl>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>Setup</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntExternalServiceTable</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntExternalServiceTable</MenuItemName>
										<Text>@SUN:SUNIntExternalServiceTable</Text>
									</AxFormControl>
								</Controls>
								<Caption>Setup</Caption>
							</AxFormControl>
						</Controls>
						<Caption>General</Caption>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormActionPaneTabControl">
						<Name>IntegrationsTab</Name>
						<Type>ActionPaneTab</Type>
						<FormControlExtension
							i:nil="true" />
						<Controls>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>York</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntEDI850Processor</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntEDI850Processor</MenuItemName>
										<MenuItemType>Action</MenuItemType>
									</AxFormControl>
								</Controls>
								<Caption>York</Caption>
							</AxFormControl>
							<AxFormControl xmlns=""
								i:type="AxFormButtonGroupControl">
								<Name>Hubspot</Name>
								<Type>ButtonGroup</Type>
								<FormControlExtension
									i:nil="true" />
								<Controls>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntHubspotOrderConfirmationEmailProcessor</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntHubspotOrderConfirmationEmailProcessor</MenuItemName>
										<MenuItemType>Action</MenuItemType>
									</AxFormControl>
									<AxFormControl xmlns=""
										i:type="AxFormMenuFunctionButtonControl">
										<Name>SUNIntHubspotOrderShipmentEmailProcessor</Name>
										<Type>MenuFunctionButton</Type>
										<FormControlExtension
											i:nil="true" />
										<MenuItemName>SUNIntHubspotOrderShipmentEmailProcessor</MenuItemName>
										<MenuItemType>Action</MenuItemType>
									</AxFormControl>
								</Controls>
								<Caption>Hubspot</Caption>
							</AxFormControl>
						</Controls>
						<Caption>Integrations</Caption>
					</AxFormControl>
				</Controls>
			</AxFormControl>
			<AxFormControl xmlns=""
				i:type="AxFormGroupControl">
				<Name>FormGroupControl1</Name>
				<Pattern>CustomAndQuickFilters</Pattern>
				<PatternVersion>1.1</PatternVersion>
				<Type>Group</Type>
				<WidthMode>SizeToAvailable</WidthMode>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl>
						<Name>QuickFilterControl1</Name>
						<FormControlExtension>
							<Name>QuickFilterControl</Name>
							<ExtensionComponents />
							<ExtensionProperties>
								<AxFormControlExtensionProperty>
									<Name>targetControlName</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
								<AxFormControlExtensionProperty>
									<Name>placeholderText</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
								<AxFormControlExtensionProperty>
									<Name>defaultColumnName</Name>
									<Type>String</Type>
								</AxFormControlExtensionProperty>
							</ExtensionProperties>
						</FormControlExtension>
					</AxFormControl>
				</Controls>
				<ArrangeMethod>HorizontalLeft</ArrangeMethod>
				<FrameType>None</FrameType>
				<Style>CustomFilter</Style>
				<ViewEditMode>Edit</ViewEditMode>
			</AxFormControl>
			<AxFormControl xmlns=""
				i:type="AxFormGridControl">
				<Name>FormGridControl1</Name>
				<Type>Grid</Type>
				<FormControlExtension
					i:nil="true" />
				<Controls>
					<AxFormControl xmlns=""
						i:type="AxFormComboBoxControl">
						<Name>SUNIntOutboundQueueTable_SUNIntQueueType</Name>
						<Type>ComboBox</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNIntQueueType</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
						<Items />
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormComboBoxControl">
						<Name>SUNIntOutboundQueueTable_SUNRecordStatus</Name>
						<Type>ComboBox</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNRecordStatus</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
						<Items />
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormComboBoxControl">
						<Name>SUNIntOutboundQueueTable_SUNIntEventType</Name>
						<Type>ComboBox</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNIntEventType</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
						<Items />
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormStringControl">
						<Name>SUNIntOutboundQueueTable_SUNIntPrimaryReference</Name>
						<Type>String</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>SUNIntPrimaryReference</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormDateTimeControl">
						<Name>SUNIntOutboundQueueTable_CreatedDateTime</Name>
						<Type>DateTime</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>CreatedDateTime</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
					</AxFormControl>
					<AxFormControl xmlns=""
						i:type="AxFormStringControl">
						<Name>SUNIntOutboundQueueTable_CreatedBy</Name>
						<Type>String</Type>
						<FormControlExtension
							i:nil="true" />
						<DataField>CreatedBy</DataField>
						<DataSource>SUNIntOutboundQueueTable</DataSource>
					</AxFormControl>
				</Controls>
				<Style>Tabular</Style>
			</AxFormControl>
		</Controls>
	</Design>
	<Parts />
</AxForm>
```

---

## Critical XML Rules (Common Failure Points)

| Rule | Consequence if violated |
|---|---|
| Every `<AxFormControl>` inside `<Controls>` must have `xmlns=""` | Metadata load failure — VS won't see the control |
| Every typed control must have `i:type="Ax..."` | Control treated as unknown type; compile error |
| Every typed control must have `<FormControlExtension i:nil="true" />` | Metadata deserialization failure |
| `<Items />` required on all `<ComboBox>` controls | Metadata load error |
| `<MenuItemType>Action</MenuItemType>` required for action menu items | Button silently opens wrong menu item type |
| QuickFilterControl must NOT have `xmlns=""` or `i:type` on the `<AxFormControl>` wrapper | Extension parsing failure |
| DataSource `<Name>` must match `<Table>` for primary data sources | Binding errors at runtime |
| SourceCode child elements must always be present (even empty) | XML parse failure on metadata load |
| File name must exactly match `<Name>` element | Object not recognized by metadata system |
| Top-level element order must be Name → SourceCode → DataSources → Design → Parts | Metadata deserialization failure |

---

## Form Development Code Rules (X++)

- Always call `super()` in method overrides (`init`, `run`, `close`, datasource methods).
- In `DataSource.init()`, call `super()` before adding sort fields or query modifications.
- For button `clicked()` overrides, call `super()` last (after custom logic).
- Use `element.query()` / `this.queryBuildDataSource()` in data source overrides — not `FormRun.query()` from a control.
- Never place heavy data access in `form.init()` — use `DataSource.executeQuery()` or `DataSource.init()` instead.
- Use `QueryFilter` (not `QueryRange`) for filtering on outer-joined data sources to avoid incorrect record exclusion.
- Set `InsertIfEmpty=No` on root data sources for forms that open in View mode to prevent a phantom blank record.
- Labels must be sentence case — the framework auto-uppercases `ButtonGroup`, `ActionPaneTab`, and FactBox captions.

---

## SUN Naming Conventions

| Artifact | Pattern | Example |
|---|---|---|
| Form XML file | `SUN{EntityName}.xml` | `SUNIntOutboundQueueTable.xml` |
| Form `<Name>` | `SUN{EntityName}` | `SUNIntOutboundQueueTable` |
| classDeclaration class name | `SUN{EntityName}` (PascalCase) | `SUNINTOutboundQueueTable` |
| Data source `<Name>` | Same as table name | `SUNIntOutboundQueueTable` |
| Data-bound control | `{DataSourceName}_{FieldName}` | `SUNIntOutboundQueueTable_SUNIntQueueType` |
| ActionPane | `ActionPane` or `FormActionPaneControl1` | `ActionPane` |
| Grid | `Grid` or `FormGridControl1` | `Grid` |
| Filter group | `FilterGroup` or `FormGroupControl1` | `FilterGroup` |
| QuickFilter | `QuickFilter` or `QuickFilterControl1` | `QuickFilter` |
| ButtonGroup captions | Sentence case (framework renders ALL CAPS) | `Maintain`, `General`, `Setup` |

