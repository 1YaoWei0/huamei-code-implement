---
name: d365-recurring-integrations
compatibility: GitHub Copilot CLI
description: >
  Builds repeatable test harnesses for Dynamics 365 Finance and Operations recurring integration
  endpoints and similar HTTP APIs. Use when the user wants to connect to one or more services,
  run the same request across multiple environments or auth schemes, automatically obtain OAuth2
  bearer tokens, capture responses and timings, compare outcomes, reuse saved prior runs, or
  automate smoke/regression checks for an endpoint. Prefer this skill whenever the task is about
  testing an endpoint repeatedly rather than one-off curl use.
---

# D365 Recurring Integrations

Use this skill when a user wants a repeatable way to exercise an endpoint across services, environments, or auth modes.

## Interview first

Ask one question at a time. Use multiple choice whenever the answer is one of a few likely options.

### Step 1 — Select or create an environment

At skill start, scan `references/environments/` for saved environment files. Present a selection dialog showing each environment by its `label`, with **"Create new environment"** as the last option.

**Creating a new environment** — collect these values one at a time, then save to `references/environments/<environmentId>.json` before continuing:

- Base URL (e.g. `https://contoso-dev.sandbox.operations.dynamics.com`)
- Friendly label (e.g. `Contoso DEV (Sandbox)`) — shown in future selection dialogs
- Tenant ID
- Client ID
- `encryptedSecretFile` path (GPG symmetrically-encrypted secret file, AES256). If not provided, the runner falls back to the default file `%USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg` if it exists. There is no environment-variable override for this path.
  - **How this works:** the runner is only ever a pipe *client* — it never invokes `gpg`, handles the passphrase, or writes the secret to disk. A separate "holder" process (`scripts/Set-D365ClientSecret.ps1`) creates the encrypted file (if needed), decrypts it into its own memory, and serves it over a local named pipe restricted by ACL to the current Windows user. The passphrase and secret value are typed into the holder's own console — never echoed, logged, or seen by Copilot.
  - **Detect before spawning (IMPORTANT):** Before asking about the secret, try the run first. If it fails with "no secret holder is running," that error message already contains the exact `Start-Process` command to launch one — use it as-is rather than composing your own.
  - **You may spawn the holder yourself** via that `Start-Process` command — this opens a NEW, separate, visible console window; the passphrase is typed into *that* window, not into your own tool output, so this does not violate the "never handle the secret" rule. The command uses `-PassThru`, which prints the spawned process's PID **number** to your tool output — read that number from the output and remember it (as a literal number in your own context, not a shell variable: separate tool calls do not share shell state, so a `$proc` you set in one call will not exist in a later one). If the user says they're done with the session, run `Stop-Process -Id <that-number> -Force`; otherwise the holder self-exits on its own after its idle timeout (default 5 minutes) or whenever the user closes its window.
  - For CLI question prompts, **do not** say "leave blank." Instead say: **"Press Esc to set this later and use the default `.gpg` file path."**

Derive `environmentId` as the first DNS label of the base URL hostname (e.g. `contoso-dev`).

**Holder script:** `scripts/Set-D365ClientSecret.ps1` is the one script that handles both creating the encrypted file and holding/serving the decrypted secret — see its own comment-based help (`Get-Help .\scripts\Set-D365ClientSecret.ps1 -Full`) for full details. When a run fails with "no secret holder is running," spawn one with the command from that error message, e.g.:

```powershell
Start-Process pwsh -ArgumentList '-NoLogo','-NoProfile','-File','<skill-base-dir>\scripts\Set-D365ClientSecret.ps1','-EncryptedSecretFile','<encryptedSecretFile-from-environment>' -WindowStyle Normal -PassThru
```

The holder will, in its own window:
1. Check for GnuPG (`gpg`), offering to install it via `winget install --id GnuPG.GnuPG -e` if missing.
2. If the encrypted file doesn't exist yet, prompt for a passphrase (twice, to catch typos) and the secret value — both via `Read-Host -AsSecureString`, never echoed — then encrypt and save it. The passphrase must meet a complexity bar (12+ characters and at least 3 of: uppercase, lowercase, digits, symbols; configurable via `-MinPassphraseLength`), with up to 5 retries before giving up. Skips this step if the file already exists (pass `-Rotate` to force recreating it).
3. Decrypt into memory (never to disk) and serve it over a named pipe derived from a hash of the encrypted file's full path (so distinct `encryptedSecretFile` values per environment never collide, even when they share a filename), until its idle timeout elapses or its window is closed.

After spawning it, ask a short question-box prompt only for confirmation (for example, `Reply "Ready" once the holder window shows it's running, or press Esc to set this later.`) — no script content in that prompt. Ask this **at most once** per environment setup; if a later run still fails, re-run the same spawn command (the holder may have timed out or been closed).

**Selecting a saved environment** — load it and proceed to step 2.

### Step 2 — Select or start a run

Scan `references/prior-runs/<environmentId>/` for saved profiles. Present a selection dialog showing **"New run"** first, followed by each profile by its `label`.

**New run** — go to the endpoint intake sections to collect endpoint type and per-run details, then execute. After the run completes, offer to save a profile (see [Profile save](#profile-save) below).

**Saved profile** — load it. Collect only the per-run inputs that change every execution (do not re-ask stable fields like activity ID or entity name):

- **recurring-import-enqueue:** ask for the payload file — fresh every run, no pre-filled default
- **message-status:** ask for the message ID — fresh every run, no pre-filled default
- **recurring-export-dequeue:** ask whether to also acknowledge this cycle (adds `-AutoAck`); never store AutoAck in the profile
- **acknowledgment:** ask for the prior `dequeue_response.bin` path (`-AckBodyFile`) — fresh every run
- **execution-id-lookup:** ask for the message ID (`-MessageId`) — fresh every run
- **execution-errors:** ask for the execution ID (`-ExecutionId`) — fresh every run

Then execute:

```powershell
& '<skill-base-dir>\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '<environment-file-path>' `
    -ProfilePath     '<profile-file-path>' `
    -PayloadFile     '<entered-path>'          # enqueue only
    -MessageId       '<entered-id>'            # message-status / execution-id-lookup
    -ExecutionId     '<entered-id>'            # execution-errors only
    -AckBodyFile     '<dequeue_response.bin>'  # standalone acknowledgment only
    -AutoAck                                   # recurring-export-dequeue (optional)
```

If the user wants to override any other value (e.g. temporarily use a different encrypted secret-file path), accept it as a named override but do not ask proactively.

After a run using a **saved profile**, do not ask about saving — the profile already exists.

### Profile save

After a **new run** completes, ask whether to save the entered values as a profile for future use. If the user agrees:

- Ask where to save:
  - Project repo (Recommended)
  - Personal Copilot folder

- Save to `references/prior-runs/<environmentId>/<filename>.json`
  - Filename:
    - With an activity ID: `<endpointType-slug>-<activityId>.json`
      - Example: `enqueue-<activityId>.json`
    - Without an activity ID: `<endpointType-slug>.json`
      - Example: `message-status.json`

- Profile fields (schema v3):
  - `schemaVersion`: 3
  - `profileId`: `<endpointType-slug>[-<activityId>]-<environmentId>` (used for run folder partitioning)
  - `label`: human-readable name shown in the profile selection dialog
  - `endpointType`, `environmentId`
  - `activityId`, `entityName` — only when relevant to the endpoint type
  - `savedAt`: ISO 8601 timestamp

- Do **NOT** store in the profile: auth fields (those live in the environment file), `defaultPayloadFile`, `messageId`, derived URLs, or `scriptFile`.

When the user chooses the personal Copilot folder, save both the profile and (if new) the environment file outside the repo.

### Environment files

Environment files live at `references/environments/<environmentId>.json` and store all connection and auth details for one D365 instance.

Fields:
- `schemaVersion`: 1
- `environmentId`: first DNS label of baseUrl (e.g. `contoso-dev`)
- `label`: friendly display name (e.g. `Contoso DEV (Sandbox)`)
- `baseUrl`, `tenantId`, `clientId`
- `encryptedSecretFile` — GPG symmetrically-encrypted secret file path, AES256 (secret value source)
- `outputRoot` — default `%USERPROFILE%\Desktop\enqueue-runs`
- `savedAt`: ISO 8601 timestamp

Do **NOT** store: the secret value itself, derived URLs (scope, tokenUrl), or any per-run data.

### Recurring import enqueue intake

When the user selects recurring import enqueue on a new run, collect these values (auth and base URL come from the selected environment):

- Activity ID
- Entity name
- File path / filename (per-run only — not saved to profile)

If the user is enqueuing a D365FO package file, tell them to enter `Manifest` for the entity name.

Derive the following at runtime from the environment file:

- Scope = `<baseUrl>/.default`
- Token URL = `https://login.microsoftonline.com/<tenantId>/oauth2/v2.0/token`
- Enqueue URL = `<baseUrl>/api/connector/enqueue/<urlencoded activityId>?entity=<urlencoded entityName>`

### Message status intake

When the user selects message status (`GetMessageStatus`) on a new run, collect this value (auth and base URL come from the selected environment):

- Message ID (the GUID returned in the response body of a successful enqueue call)

Always ask for the message ID fresh every run — it is never stored in the profile.

Derive the following at runtime from the environment file:

- Scope = `<baseUrl>/.default`
- Token URL = `https://login.microsoftonline.com/<tenantId>/oauth2/v2.0/token`
- Status URL = `<baseUrl>/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetMessageStatus`

The request is a JSON POST:

```json
POST <status-url>
Content-Type: application/json

{"messageId": "<messageId>"}
```

After the initial check runs, always display the full result before asking about additional checks:

- HTTP status code and duration (ms)
- Response headers (Authorization redacted)
- Raw response body
- Import status value mapped to its meaning from the table below

| Status | Meaning | Terminal? |
|---|---|---|
| `Enqueued` | File successfully enqueued to blob storage | No |
| `Dequeued` | File successfully dequeued from blob storage | No |
| `Acked` | Exported file acknowledged as downloaded | No |
| `Preprocessing` | Import/export operation is preprocessing | No |
| `Processing` | Import/export operation is in process | No |
| `Processed` | ✓ Completed successfully | **Yes — success** |
| `PreProcessingError` | ✗ Failed in preprocessing stage | **Yes — failure** |
| `ProcessedWithErrors` | ⚠ Completed with errors | **Yes — failure** |
| `PostProcessingFailed` | ✗ Failed during post-processing | **Yes — failure** |

If the returned status is non-terminal, ask whether the user wants to schedule additional checks. If yes, ask two questions — one at a time:

1. How many additional checks would you like? (freeform number)
2. How many seconds between each check? (freeform number)

Then re-invoke the script with those values:

```powershell
& '<skill-base-dir>\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath     '<environment-file-path>' `
    -ProfilePath         '<profile-file-path>' `
    -MessageId           '<same-message-id>' `
    -PollMaxAttempts     <user-entered-count> `
    -PollIntervalSeconds <user-entered-seconds>
```

Do not suggest defaults — let the user decide based on how long they expect processing to take.

### Recurring export dequeue intake (outbound flow)

When the user selects recurring export dequeue (`/api/connector/dequeue`) on a new run, collect this value (auth and base URL come from the selected environment):

- Activity ID (the export recurring data job GUID)

Derive the following at runtime from the environment file:

- Dequeue URL = `<baseUrl>/api/connector/dequeue/<urlencoded activityId>`
- Ack URL = `<baseUrl>/api/connector/ack/<urlencoded activityId>`

How the dequeue endpoint behaves on this platform (verified against the AOS `ConnectorController`):

- The dequeue response is a JSON **ActivityMessage** descriptor, not the raw data file:
  `{ CorrelationId, PopReceipt, DownloadLocation, IsDownLoadFileExist, FileDownLoadErrorMessage, LastDequeueDateTime }`.
- When `IsDownLoadFileExist` is `true`, the script automatically downloads the actual export file from `DownloadLocation` into the run folder (`downloaded_file.bin`). This is a read-only step.
- When the queue is empty, `IsDownLoadFileExist` is `false` and there is nothing to download or acknowledge.
- An un-acknowledged message becomes available to dequeue again every 30 minutes, so always acknowledge after a successful download.

Ask whether to acknowledge (mark the message received) as part of this run:

- Yes — dequeue, download, then acknowledge in one cycle (Recommended for a true outbound test)
- No — dequeue and download only (leave the message on the queue)

If yes, run with `-AutoAck`. The script posts the **exact dequeue ActivityMessage JSON** back to `/ack` with `Content-Type: application/json` (the `/ack` endpoint binds the body to an `ActivityMessage` object; sending it as any other content type returns HTTP 400 *"ActivityMessage was not specified in the body"*).

> **Transient ack failures:** On load-balanced D365 environments the `/ack` POST occasionally returns HTTP 400 *"ActivityMessage was not specified in the body"* even when the body and content type are correct — the request body intermittently fails to bind on the server. This is a binding failure that occurs **before** the `PopReceipt` is validated, so the message is **not** consumed. The runner automatically retries this specific 400 a few times with a short delay (`Invoke-AckPost`), so a single transient failure no longer fails the run. The saved `result.json` records `ackAttempts`.

```powershell
& '<skill-base-dir>\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '<environment-file-path>' `
    -EndpointType    'recurring-export-dequeue' `
    -ActivityId      '<activity-id>' `
    -AutoAck   # omit to dequeue + download only
```

### Acknowledgment intake (standalone)

Use the standalone acknowledgment endpoint (`/api/connector/ack`) only when the user dequeued in a previous, separate run and now wants to acknowledge it. Collect:

- Activity ID
- Ack body file — the path to a saved `dequeue_response.bin` from a prior dequeue run (this is the ActivityMessage JSON to echo back)

The `PopReceipt` inside the dequeue response is time-sensitive; acknowledge promptly after dequeuing or the message may need to be dequeued again first.

```powershell
& '<skill-base-dir>\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '<environment-file-path>' `
    -EndpointType    'acknowledgment' `
    -ActivityId      '<activity-id>' `
    -AckBodyFile     '<path-to-prior-dequeue_response.bin>'
```

### Execution ID lookup intake (`GetExecutionIdByMessageId`)

When the user selects execution ID lookup on a new run, collect this value (auth and base URL come from the selected environment):

- Message ID (the GUID returned by a successful enqueue call)

Derive the following at runtime from the environment file:

- Lookup URL = `<baseUrl>/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionIdByMessageId`

The request is a JSON POST. **Note the underscore prefix** on the parameter name:

```json
POST <lookup-url>
Content-Type: application/json

{"_messageId": "<messageId>"}
```

The response is an OData string envelope `{"value":"<executionId>"}`. An **empty** `value` means the message has not yet been processed into an execution (e.g., status is still `Enqueued`). Feed a non-empty execution ID into an execution errors run.

### Execution errors intake (`GetExecutionErrors`)

When the user selects execution errors on a new run, collect this value (auth and base URL come from the selected environment):

- Execution ID (from a prior execution ID lookup, or a known DMF execution ID)

Derive the following at runtime from the environment file:

- Errors URL = `<baseUrl>/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionErrors`

The request is a JSON POST (no underscore on this parameter name):

```json
POST <errors-url>
Content-Type: application/json

{"executionId": "<executionId>"}
```

The response is an OData string envelope `{"value":"<json-array-of-errors>"}`. A `value` of `"[]"` means the execution completed without errors.

### Question 1: What are we testing?

Offer these choices when they fit the request:

- Recurring import enqueue (`/api/connector/enqueue`) (Recommended)
- Recurring export dequeue (`/api/connector/dequeue`)
- Acknowledgment (`/api/connector/ack`)
- Message status (`GetMessageStatus`)
- Execution errors (`GetExecutionErrors`)
- Execution ID lookup (`GetExecutionIdByMessageId`)
- Another HTTP endpoint

### Question 2: What HTTP method should the harness use?

Do not ask this if the first answer already determines the method.

Use these derived defaults:

- Recurring import enqueue (`/api/connector/enqueue`) -> POST
- Recurring export dequeue (`/api/connector/dequeue`) -> GET
- Acknowledgment (`/api/connector/ack`) -> POST
- Message status (`GetMessageStatus`) -> POST
- Execution errors (`GetExecutionErrors`) -> POST
- Execution ID lookup (`GetExecutionIdByMessageId`) -> POST

Only ask for the method when the user selected "Another HTTP endpoint" or the route is otherwise ambiguous. In that case, offer:

- POST
- GET
- PUT
- PATCH
- DELETE

### Question 3: How should the endpoint authenticate?

For all D365 recurring integration endpoints, auth is handled by the selected environment — OAuth2 bearer token using the environment file's `tenantId`, `clientId`, and encrypted secret-file source (`encryptedSecretFile`, GPG). Do not ask the user for auth details.

Only ask this question when the user selected **"Another HTTP endpoint"** or explicitly says the auth scheme is not bearer token. In that case, offer:

- OAuth2 bearer token / Microsoft Entra ID app registration (Recommended)
- No auth
- API key
- Basic auth
- Other

If OAuth2 is selected for a non-D365 endpoint, ask for:

- Base URL
- Tenant ID
- Client ID
- Encrypted secret-file path (GPG symmetric, AES256)

If the user provides an encrypted secret-file path, read the secret from its holder process at runtime, over the named pipe (see Step 1). If it is omitted, use the default file `%USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg`. Never ask them to paste the secret into chat.
When asking this question, apply the same **detect-before-spawning** rule from Step 1: only spawn (or tell the user to run) `scripts/Set-D365ClientSecret.ps1` if a run actually fails with "no secret holder is running," and keep the prompt short.

### Question 4: What should the harness capture?

Offer these choices:

- Status code, timing, headers, and body (Recommended)
- Status code only
- Status code and timing
- Full body diff between runs
- All of the above

## Core workflow

1. Capture the request contract.
   - Method
   - Base URL / path
   - Auth source (bearer token for recurring integrations unless the user says otherwise)
   - OAuth2 authority, client ID, encrypted secret-file path or certificate path, and the derived scope/token URL when bearer auth is required
   - Activity ID and entity name for recurring import enqueue
   - File path / filename for file payloads
   - Headers
   - Query string
   - Body or payload
   - Repeat count
   - Expected status and key response fields

2. Normalize the test matrix.
   - Create one row per service/environment combination.
   - Keep the request shape identical unless a service requires a known override.
   - Keep secrets in environment variables or other ephemeral inputs, never in files.
   - If the target uses OAuth2, fetch a bearer token once per run or refresh cycle and attach it as `Authorization: Bearer <token>`.
   - When the user gives a recurring-integration URL, map it to the canonical D365 route first and use that to choose the right method and body type.

3. Run the endpoint the same way every time.
   - Always use the skill's reusable script at `scripts/Invoke-D365RecurringIntegration.ps1`. Do not generate a bespoke per-run script.
   - Invoke it with `-ProfilePath` when a saved profile exists, plus any parameter overrides (most commonly `-PayloadFile` or `-BaseUrl`).
   - For new runs without a saved profile, pass all values as individual parameters.
   - For OAuth2 targets, the runner tries to read the secret from a live holder process over a named pipe (derived from a hash of `encryptedSecretFile`'s full path), and fails with the exact `Start-Process` command to spawn one if no holder answers. The runner itself never touches gpg, the passphrase, or disk for the secret.
   - For OAuth2 targets, the script obtains the bearer token automatically and reuses it for the duration of the run.
   - The script records status code, duration, response headers (Authorization redacted), body, and error text for each run.
   - Run results are saved into timestamped folders partitioned by `profileId`, so body diffs are always scoped to the same profile and never compare unrelated runs.

4. Report results in a compact table.
   - Service / environment
   - Request identity
   - Status
   - Duration
   - Pass / fail
   - Notes for retries, auth failures, or body diffs

## Reusable scripts

The skill ships one reusable runner. **Do not generate bespoke per-run scripts.**

### `scripts/Invoke-D365RecurringIntegration.ps1`

Accepts `-EnvironmentPath <json>` plus either `-ProfilePath <json>` or individual parameters. Individual parameters override profile/environment values.
All derived values (`scope`, `tokenUrl`, `enqueueUrl`, `dequeueUrl`, `ackUrl`, status/execution OData URLs) are recomputed at runtime from the canonical fields,
so overriding `-BaseUrl` or `-TenantId` always produces a correct URL regardless of what is stored in the profile.

**Key parameters:**

| Parameter | Purpose |
|---|---|
| `-EnvironmentPath` | Path to a saved environment JSON — supplies baseUrl, tenantId, clientId, encryptedSecretFile, outputRoot |
| `-ProfilePath` | Path to a saved profile JSON — supplies endpointType, activityId, entityName |
| `-EndpointType` | Endpoint to call: `recurring-import-enqueue`, `recurring-export-dequeue`, `acknowledgment`, `message-status`, `execution-id-lookup`, `execution-errors` |
| `-PayloadFile` | Override the payload file — most common daily variation for enqueue runs |
| `-MessageId` | Message ID for `message-status` and `execution-id-lookup` runs — always supplied at runtime, never stored |
| `-ExecutionId` | Execution ID for `execution-errors` runs — always supplied at runtime, never stored |
| `-ActivityId` | Recurring data job GUID — required for enqueue, dequeue, and ack |
| `-AutoAck` | For `recurring-export-dequeue`: dequeue, download the file, then acknowledge in one cycle |
| `-AckBodyFile` | For standalone `acknowledgment`: path to a prior `dequeue_response.bin` to echo back to `/ack` |
| `-BaseUrl` | Override the environment base URL |
| `-EncryptedSecretFile` | Override the GPG-encrypted secret-file path |
| `-OutputRoot` | Override the results root folder |
| `-PollIntervalSeconds` | For `message-status`: seconds between rechecks. Set by user after the initial check if status is non-terminal. |
| `-PollMaxAttempts` | For `message-status`: number of additional checks to run. Set by user after the initial check if status is non-terminal. |

**Precedence:** explicit params > environment file fields > profile fields > built-in defaults

**Run results** are partitioned as `<OutputRoot>\<profileId>\<timestamp>\` so body diffs always compare runs of the same profile.

Schema v1 profiles (from before this refactor) are accepted with a warning; `scriptFile` and stored derived URLs are ignored.

## Default behavior

- Start with read-only or otherwise safe requests when possible.
- Ask before replaying a mutating request unless the user explicitly asked for it.
- If the user wants to test multiple services, build a single matrix and run the same payload against each one.
- If OAuth2 is involved, prompt for any missing tenant, client, encrypted secret-file path, base URL, activity ID, or entity name values before building the harness.
- If a saved profile exists, offer it first and reuse it unless the user chooses a new run.
- If the user is missing a critical detail, ask one focused question before generating the harness.
- If the user is unsure what values to select, provide the most likely choices for D365 recurring integrations instead of leaving the prompt open-ended.

## Useful output shape

When this skill is used well, the final answer should make it easy to see:

- what was tested
- which service or environment each request hit
- whether the request succeeded
- how long it took
- what changed between runs

## Good fit examples

- "I need to hit the same API on dev, test, and prod and compare the responses."
- "Can you make a repeatable smoke test for this webhook endpoint?"
- "I want to run the same request against a few services with different auth headers and capture the results."
- "Turn this one-off curl into a reusable endpoint test."
