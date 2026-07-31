# X++ Integration Patterns — Code Review Checklist

Use this checklist to validate integration patterns in D365 F&O code.

---

## Custom Services (SOAP / JSON)

### Rules to Enforce

- Request/Response classes must have `[DataContractAttribute]`.
- Each exposed property must have `[DataMemberAttribute('Name')]`.
- Use `parm` pattern for all data contract properties.
- Register service in AOT Services node, add to a Service Group for deployment.
- JSON endpoints: `/api/services/<group>/<service>/<operation>`.
- Flag service methods that lack proper input validation.

---

## OData (Data Entities)

### Rules to Enforce

- OData is the **preferred integration method** for external systems.
- `PublicEntityName` and `PublicCollectionName` must differ **from each other** (OData requires distinct entity type and entity set names — convention: singular entity name, plural collection name).
- `EntityKey` fields must map to the **natural business key** (not RecId). Flag RecId as entity key.
- Outer join related tables to flatten the entity.
- Staging table required for Data Management Framework imports.
- Sensitive fields (`RecId`, `DataAreaId`): mark as `Private` to hide from OData.
- Cross-company queries: `?cross-company=true&$filter=dataAreaId eq 'USMF'`.
- For bulk import/export, use **DMF** instead of OData. Flag OData used for bulk operations.

---

## Electronic Reporting (ER)

### Rules to Enforce

- Prefer ER over SSRS for new outbound document formats when business users need configurability.
- Three components: Data model → Model mapping → Format.
- Use `ERObjectsFactory::createFormatMappingRunByFormatMappingId()` to invoke from X++.
- ER configurations stored in the Global repository (LCS), imported per environment.
- Flag SSRS reports created for use cases better suited to ER.

---

## Data Management Framework (DIXF)

### Rules to Enforce

- Data entity must have a staging table for DMF support.
- Staging table naming convention: `<EntityName>Staging`. Flag non-conforming names.
- DMF runs in two phases: **staging** → **target write**.
- For programmatic staging-to-target execution: `DmfEntityWriter::moveEntityStagingToTarget()` **does not exist** — confirmed absent from `DmfEntityWriter` (`ApplicationFoundation`) **[verified in AOT]**. `DmfEntityWriter` is a `RunBaseBatch`/`DMFImportEntityTask` orchestrator invoked via its `run()` method (normally through the DMF job/batch framework, not called directly); the actual staging→target copy happens on the entity class itself via `entityClass.copyStagingToTarget(_definitionGroupExecution, entityTableId)`. Flag any code calling a `moveEntityStagingToTarget` method — it should instead run the entity through the standard DMF execution/batch pipeline.
- Flag direct table inserts that bypass the entity/DMF pipeline for import scenarios.

---

## Recurring Integration (REST API)

### Architecture Rules

- External system authenticates via **OAuth 2.0**.
- Activity ID (GUID) per recurring job — flag reuse across different jobs/environments.
- Entra AD Application ID must be registered on the job's authorization policy.

### Import Flow Rules

1. POST to `/api/connector/enqueue/<activityId>` — store messageId.
2. Poll `GetMessageStatus` until terminal status.
3. If `ProcessedWithErrors`: get execution ID → get errors.
4. On terminal error: retry enqueue or raise alert.

### Export Flow Rules

1. GET from `/api/connector/dequeue/<activityId>`.
2. If response has data: consume records.
3. **POST to `/api/connector/ack/<activityId>`** — **mandatory**. Flag missing acknowledgment.
4. If empty: wait for next recurrence interval.

### Key Rules to Enforce

- **Activity ID is per recurring job** — flag reuse across jobs/environments.
- **Acknowledge every dequeue** — failure to ACK causes same file re-served every 30 minutes.
- **Force HTTPS** in middleware. Flag HTTP usage.
- Enable **Prevent upload when zero records** on recurring export jobs.
- **Sequential processing** only available for file mode, not data package mode.
- **Not supported on-premises** — flag on-prem recurring integration attempts.

---

## Consuming External Web Services (.NET / HttpClient)

### Rules to Enforce

- Wrap `HttpClient` in a `using` block. Flag unmanaged HttpClient instances.
- Set explicit timeout: `httpClient.Timeout = System.TimeSpan::FromSeconds(30)`.
- Handle timeouts explicitly — flag missing timeout handling.
- **Store service URLs and credentials in Key Vault** — flag hardcoded URLs, tokens, or credentials.
- Use `KeyVaultCertificateTable` / `KeyVaultParameters` to retrieve secrets at runtime.
- For recurring outbound calls, wrap in a batch job to avoid interactive session timeouts.
- Use `.GetAwaiter().GetResult()` for async .NET calls from X++.
- Flag missing error handling on `HttpResponseMessage` — always check `IsSuccessStatusCode`.

---

## Business Events (Custom)

Two-class pattern — event + contract:

```xpp
[BusinessEvents(classStr(SalesInvoicePostedBusinessEventContract),
    'AccountsReceivable:SalesOrderInvoicePostedBusinessEventName',
    'AccountsReceivable:SalesOrderInvoicePostedBusinessEventDescription',
    ModuleAxapta::SalesOrder)]
public class SalesInvoicePostedBusinessEvent extends BusinessEventsBase
```

### Rules to Enforce

- **Event class** extends `BusinessEventsBase`: static `newFrom<Buffer>()` constructor, `private void new()`, private `parm` methods for state, and `buildContract()` decorated `[Wrappable(false), Replaceable(false)]`.
- **Contract class** extends `BusinessEventsContract` with `[DataContract]`: private fields, a **`protected` `initialize()`** (protected so CoC extensions can add payload fields), static constructor, `parm` methods.
- Naming: `<NounPhrase><PastTenseAction>BusinessEvent` (e.g., `VendorInvoicePostedBusinessEvent`).
- The `BusinessEvents` attribute's name/description label IDs are referenced **without the `@`** — flag `@`-prefixed labels there (stores localized text).
- **Send where the payload is available; sending binds to the transaction commit** — the event isn't sent if the transaction aborts. Flag sends outside the transaction that produced the data.
- Send unconditionally as a rule; guard only *expensive* payload-building logic with `BusinessEventsConfigurationReader::isBusinessEventEnabled()`.
- Documents on the source document framework should instead extend `SourceDocumentStateInProcess.getBusinessEvent()` rather than hand-rolled send points.
- Delivery order is **not guaranteed** and duplicates are possible — consumers must key on the control number for idempotency; flag integrations that assume ordered, exactly-once delivery.

---

## Feature Management

- Check feature state with `FeatureStateProvider::isFeatureEnabled(MyFeature::instance())` — flag hand-rolled parameter flags for functionality that should be a feature class.
- A feature class implements `IFeatureMetadata` and is exported: `[ExportAttribute(identifierStr(Microsoft.Dynamics.ApplicationPlatform.FeatureExposure.IFeatureMetadata))]`.
- Metadata can be gated via the **FeatureClass** property (menus, menu items, enum values, table/view fields) — prefer it over code-hiding UI elements.
- Don't cache feature state in long-lived objects — evaluate at the decision point.
- Feature management workspace support for custom/ISV features has version-dependent limitations — verify behavior on your version before relying on the workspace for rollout.

---

## SSRS Reporting Patterns

### Report Data Provider (RDP) Rules

- Extend `SRSReportDataProviderBase`.
- Decorate with `[SRSReportParameterAttribute(classStr(...))]`.
- Temp table getter must have `[SRSReportDataSetAttribute('TableName')]`.
- Override `processReport()` for data population.
- Use `this.parmDataContract()` to retrieve the contract.

### Report Contract Rules

- Must have `[DataContractAttribute]`.
- Properties use `[DataMemberAttribute('Name')]` and `parm` pattern.

### Report Controller Rules

- Extend `SrsReportRunController`.
- `main()` must use `ssrsReportStr()` compile-time function for report name. Flag hardcoded report strings.
