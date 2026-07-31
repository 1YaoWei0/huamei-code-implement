# SIF Entity — Wiring Up to Core Engine

After creating entity objects, two existing core engine files must be updated for every new entity.

---

## Step 5 — Update Message Form (`initFormDataSources`)

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}MessageForm.xml`

Add a `case` to the `initFormDataSources()` switch statement so the workspace form can display
message detail records for the new entity:

```xpp
    protected void initFormDataSources()
    {
        switch (entityName)
        {
            // ... existing cases ...

            // {IntTicket} {Author} - {Date} begin
            case tableStr({Prefix}{IntCode}{EntityName}Entity):
                companyMessageDataSourceName = this.addMessageDataSource(
                    tableStr({Prefix}{IntCode}{EntityName}Message),
                    DataSourceLinkTypePropertyValues::Delayed);
                break;
            // {IntTicket} {Author} - {Date} end
        }
    }
```

> **Rule:** Every entity that needs to show its payload in the SIF workspace form must have a
> case here. The value passed to `addMessageDataSource` is the **message table name**
> (not the entity view name). `DataSourceLinkTypePropertyValues::Delayed` is always the correct
> link type — it defers loading the message detail records until the workspace form section is
> activated, avoiding unnecessary queries on form open.

---

## Step 6 — Update Direction Validator Helper (Outbound only)

**File:** `Metadata\{Model}\{Model}\AxClass\{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper.xml`

For **outbound-only** entities, add a case to `validate{IntCode}IntegrationDirection()` to
enforce that the entity setup record uses `DynamicsToExternal` sync method:

```xpp
    public boolean validate{IntCode}IntegrationDirection()
    {
        boolean ret = true;

        switch (gIntEntitySetup.EntityId)
        {
            // ... existing cases ...

            // {IntTicket} {Author} - {Date} begin
            case tableNum({Prefix}{IntCode}{EntityName}Entity):
            // {IntTicket} {Author} - {Date} end
                if (gIntEntitySetup.EntitySyncMethod != sunIntEntitySyncMethod::DynamicsToExternal)
                {
                    ret = checkFailed("@sunInt:SyncMethodMustBeD365ToExt");
                }
                break;
        }

        return ret;
    }
```

> **Rules:**
> - **Outbound entities** (D365→External): add a case, enforce `DynamicsToExternal`.
> - **Inbound entities** (External→D365): do **not** add a case — the default (no restriction)
>   applies and `ExternalToDynamics` is implicitly correct.
> - **Bidirectional entities**: do **not** add a case. Bidirectional entities are built to process
>   messages in both directions, so both `DynamicsToExternal` and `ExternalToDynamics` are valid
>   sync methods — no direction restriction should be enforced. This pattern is uncommon but
>   supported.
> - Multiple entity `tableNum()` values can share a single `case` block if they have identical
>   direction requirements (see `{Prefix}{IntCode}PickTicketHeaderEntity` / `{Prefix}{IntCode}PickTicketLinesEntity`
>   as an example).
