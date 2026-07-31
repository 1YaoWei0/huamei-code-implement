# SIF Integration — Creation Order and Rules

## Creation Order (Dependency-Safe)

Follow this order to avoid compile-time forward reference errors:

1. Enum extension value (in `sunIntIntegrationType.{Prefix}.xml`)
2. *(If using dedicated module)* `NumberSeqModule.{Prefix}.xml` enum extension value
3. EDT (`{Prefix}{IntCode}OutboundMessageId`)
4. Number sequence module class
5. Update `{Prefix}Form_sunIntParameters_Extension` (SeqModule load)
6. *(Optional)* Parameters table (`{Prefix}{IntCode}Parameters`)
7. Processing task table
8. Base entity abstract class
9. Message processing contract
10. UI builder
11. Message processing class
12. Batch task class
13. Controller class
14. Message form class
15. Entity setup event handler
16. Entity setup helper
17. *(Optional)* Outbound queue processor (if using Gateway Queue entities)
18. Security privileges (5)
19. Menu items (3)
20. Status queries (7)
21. Workspace tiles (6)
22. Workspace form
23. VS project `.rnrproj` registration

---

## Rules and Constraints

- **Never duplicate** enum values — search `sunIntIntegrationType.{Prefix}.xml` before adding.
- **`numberSeqModule()` choice:** Use `NumberSeqModule::sunIntIntegrationFramework` (shared, default)
  unless the integration needs an isolated number sequence group — then add a value to
  `NumberSeqModule.{Prefix}.xml` and return it instead.
- **Enum extensions are XML-only** — do not suggest creating them via AOT overlaying.
- **SeqModule.load()** must be called in `{Prefix}Form_sunIntParameters_Extension.init()` before
  `next init()`. This is the only way number sequences appear in the SIF parameters form.
- **`SaveDataPerCompany = No`** on the processing task table — this is cross-company data.
- **All security privileges must have labels** — an unlabeled privilege blocks security setup.
- **`doUpdate()` in batch task** is intentional — do not change to `update()`.
- **The message form delegate subscription** is mandatory — without it the workspace shows
  no message details for this integration type.
- **`createOutboundIntegrationGatewayQueue()` in base entity** is a public void stub — include it
  always so concrete entity classes can override it when needed.
- **Optional Parameters table** (`TableType = Parameter`, static `find()`) — add when the
  integration requires its own configuration fields.
- **Optional Outbound Queue Processor** — add only when entities use `IntegrationGatewayQueue`
  outbound processing. This is a **CoC extension** on `sunIntOutboundQueueProcessor` named
  `{Prefix}Class_sunIntOutboundQueueProcessor_Extension`. If the file already exists (shared by
  another integration in the same model), add new `case` blocks inside the existing methods —
  never recreate the file.
- When adding per-entity objects later, **update the helper's switch statement** and the
  **message form's `initFormDataSources()` switch** for each new entity.
- **Validate XML** before compiling using `d365-ude-xml-validation` skill.
- **Run a targeted DB sync** for the new processing task table using `d365-ude-sync-local-table`.
