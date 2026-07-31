# SIF File Type — Rules and Object Summary

## Rules and Constraints

### Routing precedence
- `parseByEntity()` is checked **before** `parseByDataType()` in the SIF base framework
- If an entity case exists in `parseByEntity()`, the `parseByDataType()` case is never reached for that entity
- Use `parseByDataType` as the default for all entities of a new file type; add `parseByEntity` only when a specific entity needs extra handling

### Field maps and parse sequences
- Always filter `parseSequenceFields` by `GatewayParseSequenceId == parseSequence.RecId` **and** `{FileTypeName}FieldLength > 0` — records with length 0 are unconfigured placeholders
- Order outbound fields by `{Prefix}{FileTypeName}FieldStartPosition asc` to ensure correct fixed-width output
- Use `subStr(_row, startPos + 1, length)` — `subStr` is 1-based; stored positions are 0-based, so always add 1

### Staging table fields
- Every inbound staging record must have `MessageId`, `MessageDirection`, `MessageType`, `DefinitionGroup`, and `ExecutionId` set in `setBaseStageFields()` — these are mandatory for SIF DMF import
- When all rows in a file belong to one message (fixed-width pattern), generate `gMessageId` once in `initMessageId()` and reuse it for every row

### Outbound file generation
- `{Prefix}SunIntGatewayParseOutbound.run()` always calls `generateFileName()` → `processMessages()` → `createOutboundQueueRecord()` in that order
- Always populate `gStream` in `processMessages()` — `createOutboundQueueRecord()` reads it to upload the file
- Filename must be set before `createOutboundQueueRecord()` is called; `generateFileName()` runs first, but `deriveFileName()` (record-driven) is called inside `processMessages()` from the first record
- `gFileName` defaults to `""` — check for empty string before assigning to avoid double-assignment on multi-record loops

### Extension updates (avoid duplicates)
- Both `{Prefix}Class_sunIntGatewayParseService_Extension` and `{Prefix}Class_sunIntOutboundQueueProcessor_Extension` are **single shared files** edited by every integration
- Always read the current file before adding a `case` — never overwrite other teams' cases
- Add `next parseByDataType()` / `next parseByEntity()` at the top of each method if it is not already there (do not add it twice)

### Table extensions (shared files)
- `sunIntGatewayParseSequenceFields.pac.xml` and `sunIntInterfaceMappings.pac.xml` are **shared** table extension files
- Always read the existing file and **add fields** inside the existing `<Fields>` block; never create a new file with the same name

---

## Summary of New Objects

| Step | Object type | Name pattern | Required? |
|------|------------|--------------|-----------|
| 1 | AxEnumExtension | `sunIntInterfaceDataType.pac` (update) | Always |
| 2 | AxEdt (×3) | `{Prefix}{FileTypeName}Field*` | Fixed-width only |
| 3 | AxTableExtension | `sunIntGatewayParseSequenceFields.pac` (update) | Fixed-width only |
| 4 | AxClass (inbound) | `{Prefix}IntGatewayParse_{FileTypeName}` | Inbound |
| 5 | Class extension update | `{Prefix}Class_sunIntGatewayParseService_Extension` (update) | Inbound |
| 5b | AxClass (entity-specific) | `{Prefix}IntGatewayParse_{EntitySpecific}` | Optional |
| 6 | AxClass (outbound base) | `{Prefix}SunIntGatewayParseOutbound_{FileTypeName}` | Outbound |
| 7 | AxClass (outbound concrete) | `{Prefix}IntGatewayParseOutbound_{IntCode}{EntityName}` | Optional |
| 8 | Class extension update | `{Prefix}Class_sunIntOutboundQueueProcessor_Extension` (update) | Outbound |
| 9 | AxTableExtension | `sunIntInterfaceMappings.pac` (update) | Optional |
| 10a | AxTable | `{Prefix}{IntCode}{FileTypeName}Config` | Optional |
| 10b | AxSecurityPrivilege (×2) | `{Prefix}{IntCode}{FileTypeName}ConfigMaintain/View` | Optional |
| 10c | AxMenuItemDisplay | `{Prefix}{IntCode}{FileTypeName}Config` | Optional |
