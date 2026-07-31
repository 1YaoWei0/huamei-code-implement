# SIF Entity — Creation Order and Rules

---

## Creation Order (Dependency-Safe)

1. Message table (`{Prefix}{IntCode}{EntityName}Message`)
2. Staging table (`{Prefix}{IntCode}{EntityName}Staging`)
3. Data entity view (`{Prefix}{IntCode}{EntityName}Entity`) — depends on message table
4. Entity implementation class — depends on entity view and message table
   - **4a** for direct message-table outbound
   - **4b** for inbound
   - **4c** for gateway queue outbound
5. Update `{Prefix}Int{IntCode}MessageForm` (`initFormDataSources`)
6. *(Direct outbound / Step 4a only)* Update `{Prefix}Int{IntCode}Table_sunIntEntitySetup_Helper`
7. *(Gateway queue / Step 4c only)* Update `{Prefix}Int{IntCode}OutboundQueueProcessor.parseByEntity()`
8. VS project `.rnrproj` registration

---

## Rules and Constraints Summary

| Rule | Detail |
|------|--------|
| `Message` field is mandatory | Every message table must have `RefRecId Message` FK to `sunIntMessage.RecId` |
| Direction determines data source | Outbound → `sunIntMessage`; Inbound → `sunIntMessageEntity` — never mix |
| `processingKey()` must match EntityKey | The field IDs returned must be identical to the entity view's `<Keys>` section |
| `entityId()` returns entity view table ID | Not the message table — always `tableNum({EntityName}Entity)` |
| Staging mirrors entity view fields | Every field on the entity view must also exist in the staging table |
| `canProcessInbound()` on outbound entities | Must return `false` when entity is outbound-only |
| Direction helper: direct outbound only | Add cases for `DynamicsToExternal` entities using Step 4a; gateway queue and inbound need no case |
| `initFormDataSources()` always updated | Without this case the workspace shows no payload detail |
| Gateway queue: `overrideProcessOutboundMessage()` returns `true` | Signals the base pipeline that outbound is handled; must also call `createOutboundIntegrationGatewayQueue()` |
| Gateway queue: update `parseByEntity()` | Add a case to the integration's `OutboundQueueProcessor` for every gateway queue entity |
| DB sync required | Run `d365-ude-sync-local-table` for both the message table and staging table |
| Validate XML before compile | Run `d365-ude-xml-validation` before compiling |
