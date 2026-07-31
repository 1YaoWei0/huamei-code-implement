# D365 Recurring Integrations — Copilot Skill

A GitHub Copilot CLI skill that turns the Dynamics 365 Finance & Operations **recurring
integration** REST endpoints into a repeatable, scriptable test harness. It interviews you for
the few details that change per run, obtains an OAuth2 bearer token automatically, calls the
correct endpoint, and captures status, timing, headers, body, and (for exports) the downloaded
file — saving every run to a timestamped folder for later comparison.

> The skill logic (`scripts/` + `SKILL.md`) is **project‑agnostic**. The examples and
> "screenshots" in this README use a fictional `contoso-dev` environment. Your own saved
> environments and run profiles live under `references/` and are never required by the skill code.

---

## Table of contents

1. [Recurring integrations in 5 minutes](#recurring-integrations-in-5-minutes)
2. [The integration REST APIs](#the-integration-rest-apis)
3. [What this skill does](#what-this-skill-does)
4. [Folder layout](#folder-layout)
5. [How to use it (interview flow)](#how-to-use-it-interview-flow)
6. [The reusable runner](#the-reusable-runner)
7. [Endpoint walkthroughs (with simulated screenshots)](#endpoint-walkthroughs)
   - [Recurring import — enqueue](#1-recurring-import--enqueue)
   - [Message status](#2-message-status)
   - [Recurring export — dequeue (+ download + ack)](#3-recurring-export--dequeue--download--ack)
   - [Acknowledgment (standalone)](#4-acknowledgment-standalone)
   - [Execution ID lookup](#5-execution-id-lookup)
   - [Execution errors](#6-execution-errors)
8. [Run artifacts](#run-artifacts)
9. [Platform notes & gotchas](#platform-notes--gotchas)
10. [Security](#security)
11. [References](#references)

---

## Recurring integrations in 5 minutes

Recurring integration is a Dynamics 365 F&O capability that **exchanges documents/files between
F&O and any third‑party application or service**. It builds on **data entities** and the **Data
management framework**, supports multiple document formats, source mapping, XSLT transforms and
filters, and exposes **secure REST APIs** protected by OAuth 2.0.

**The moving parts:**

| Concept | What it is |
|---|---|
| **Data project** | An *Import* or *Export* project in the Data management workspace. Defines entities, field maps, transforms, and (for export) filters. |
| **Recurring data job** | A scheduled job attached to a data project. Its authorization policy lists the **Microsoft Entra application ID** allowed to call it. Configured for **File** or **Data package**, with an optional *Process messages in order* flag for imports. |
| **Activity ID** | The GUID of the recurring data job, taken from the **ID** field on the *Manage scheduled data jobs* page. Every REST call targets a specific activity ID. |
| **File vs Data package** | *File* = your integration pushes/pulls individual files in the entity's format. *Data package* = a zipped bundle of multiple data files handled as a single unit. |
| **Message** | A unit of work created when you enqueue (import) or when an export produces output. Each message has a status you can poll. |

**Authorization** uses the same OAuth 2.0 model as other F&O service endpoints: register an app in
Microsoft Entra ID, grant it access, and enter that application ID on the recurring job's
*Set up authorization policy* tab. This skill performs the **client‑credentials** grant for you.

> Not supported on Dynamics 365 Finance + Operations (on‑premises).

---

## The integration REST APIs

| Purpose | Method & route | Body |
|---|---|---|
| **Import (enqueue)** | `POST /api/connector/enqueue/<activityId>?entity=<entity>` | File/package bytes as a memory stream |
| **Export (dequeue)** | `GET /api/connector/dequeue/<activityId>` | — (returns the data package, or a JSON descriptor — see notes) |
| **Acknowledgment** | `POST /api/connector/ack/<activityId>` | **The exact body returned by `/dequeue`** |
| **Message status** | `POST /data/.../Microsoft.Dynamics.DataEntities.GetMessageStatus` | `{"messageId":"<guid>"}` |
| **Execution ID lookup** | `POST /data/.../Microsoft.Dynamics.DataEntities.GetExecutionIdByMessageId` | `{"_messageId":"<guid>"}` |
| **Execution errors** | `POST /data/.../Microsoft.Dynamics.DataEntities.GetExecutionErrors` | `{"executionId":"<id>"}` |

**Message status values:**

| Value | Meaning | Terminal? |
|---|---|---|
| `Enqueued` | File successfully enqueued to blob storage | No |
| `Dequeued` | File successfully dequeued from blob storage | No |
| `Acked` | Exported file acknowledged as downloaded | No |
| `Preprocessing` | Import/export operation is preprocessing | No |
| `Processing` | Import/export operation is in process | No |
| `Processed` | Completed successfully | **Yes — success** |
| `PreProcessingError` | Failed in preprocessing stage | **Yes — failure** |
| `ProcessedWithErrors` | Completed with errors | **Yes — failure** |
| `PostProcessingFailed` | Failed during post‑processing | **Yes — failure** |

---

## What this skill does

- **One reusable runner** (`scripts/Invoke-D365RecurringIntegration.ps1`) for all six endpoint
  types — no bespoke per‑run scripts.
- **Two‑step interview:** pick an *environment* (connection + auth), then pick or start a *run*.
- **Automatic OAuth2:** obtains a bearer token via client credentials once per run and reuses it.
- **Secret hygiene:** the runner never touches gpg, the passphrase, or the secret on disk — it reads
  the decrypted secret over a local named pipe from a separate holder process
  (`scripts/Set-D365ClientSecret.ps1`) that keeps it in memory only; never logs the secret; redacts
  `Authorization` headers in every saved artifact.
- **Full capture:** status code, duration, response headers, body, and error text per run, saved to
  a timestamped folder; body diffs against the previous run of the same profile.
- **True outbound flow:** dequeue → download the actual export file → acknowledge, in one command.

---

## Folder layout

```
d365-recurring-integrations/
├── README.md                       ← you are here
├── SKILL.md                        ← the interview/flow spec Copilot follows
├── scripts/
│   ├── Invoke-D365RecurringIntegration.ps1   ← the reusable runner (all endpoint logic)
│   └── Set-D365ClientSecret.ps1              ← creates the encrypted secret & serves it in-memory
└── references/                     ← saved DATA (accumulates as you use the skill)
    ├── environments/
    │   └── <environmentId>.json    ← connection + auth for one D365 instance
    └── prior-runs/
        └── <environmentId>/
            └── <endpoint>-<activityId>.json   ← reusable run profiles (no secrets)
```

**Environment file** (`references/environments/contoso-dev.json`):

```json
{
  "schemaVersion": 1,
  "environmentId": "contoso-dev",
  "label": "Contoso DEV (Sandbox)",
  "baseUrl": "https://contoso-dev.sandbox.operations.dynamics.com",
  "tenantId": "00000000-0000-0000-0000-000000000000",
  "clientId": "11111111-1111-1111-1111-111111111111",
  "encryptedSecretFile": "%USERPROFILE%\\.d365fo\\D365_CLIENT_SECRET.gpg",
  "outputRoot": "%USERPROFILE%\\Desktop\\enqueue-runs",
  "savedAt": "2026-01-15T09:00:00-05:00"
}
```

**Run profile** (`references/prior-runs/contoso-dev/enqueue-<activityId>.json`) — schema v3, **no
auth fields, no secret, no payload path**:

```json
{
  "schemaVersion": 3,
  "profileId": "enqueue-A1B2C3D4-...-contoso-dev",
  "label": "Customer Groups Import (Contoso DEV)",
  "endpointType": "recurring-import-enqueue",
  "environmentId": "contoso-dev",
  "activityId": "{A1B2C3D4-E5F6-7890-ABCD-EF1234567890}",
  "entityName": "Customer Groups",
  "savedAt": "2026-01-15T09:05:00-05:00"
}
```

---

## How to use it (interview flow)

From the Copilot CLI:

```
/d365-recurring-integrations
```

The skill then:

1. **Picks an environment** — shows saved environments by label, or lets you create a new one
   (base URL, label, tenant ID, client ID, encrypted secret-file path). Auth lives here, asked once.
   - For secret values, use a GPG-encrypted secret file only (`encryptedSecretFile`, default `%USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg`).
   - When collecting secret-file configuration, the skill should tell the user to run `scripts/Set-D365ClientSecret.ps1` themselves (it creates the encrypted file if needed and holds the decrypted secret in memory for a run), and ask for a ready confirmation.
   - In CLI prompt text, say **"Press Esc to set this later"** rather than "leave blank."
   - Tell the user to run the script directly by path in normal session output, then use a short question-box prompt for confirmation/input only.
2. **Picks or starts a run** — shows saved profiles for that environment, or **New run**.
3. **Asks only what changes** — e.g. the payload file for enqueue, or the message ID for status.
4. **Runs and reports**, then (for brand‑new runs) offers to save a reusable profile.

You can always bypass the interview and call the runner directly (see below).

---

## The reusable runner

`scripts/Invoke-D365RecurringIntegration.ps1`

| Parameter | Purpose |
|---|---|
| `-EnvironmentPath` | Path to an environment JSON — supplies baseUrl, tenantId, clientId, encryptedSecretFile, outputRoot |
| `-ProfilePath` | Path to a saved profile JSON — supplies endpointType, activityId, entityName |
| `-EndpointType` | `recurring-import-enqueue` \| `recurring-export-dequeue` \| `acknowledgment` \| `message-status` \| `execution-id-lookup` \| `execution-errors` |
| `-PayloadFile` | File to enqueue (per‑run; never stored) |
| `-MessageId` | Message GUID for `message-status` / `execution-id-lookup` |
| `-ExecutionId` | Execution ID for `execution-errors` |
| `-ActivityId` | Recurring data job GUID (enqueue, dequeue, ack) |
| `-AutoAck` | For dequeue: download then acknowledge in the same run |
| `-AckBodyFile` | For standalone ack: a prior `dequeue_response.bin` to echo back |
| `-BaseUrl`, `-TenantId`, `-ClientId`, `-EncryptedSecretFile` | Per‑run overrides of environment values |
| `-OutputRoot` | Override the results root folder |
| `-PollIntervalSeconds`, `-PollMaxAttempts` | For `message-status` polling |

**Resolution precedence:** explicit parameter → environment file → profile fallback → default.
All derived URLs (scope, token URL, enqueue/dequeue/ack/status/execution URLs) are **recomputed at
runtime** and never trusted from storage.

Secret handling uses GPG symmetric encryption (AES256). The runner never invokes gpg, handles the
passphrase, or writes the secret to disk — it only ever connects as a client to a "holder" process
that keeps the decrypted secret in memory. One script, `scripts/Set-D365ClientSecret.ps1`, handles
both creating the encrypted file and holding/serving it:

```powershell
& '.\scripts\Set-D365ClientSecret.ps1'
```

Run it in your own interactive shell — or have an agent launch it in a **new, separate console
window** on your behalf (`Start-Process pwsh -ArgumentList '-File','.\scripts\Set-D365ClientSecret.ps1' -WindowStyle Normal -PassThru`);
either way, the passphrase and secret are typed into that window's own console, never into an
agent's tool output, since the script prompts via `Read-Host` which only works in a real
interactive session. It will:

1. **Check for GnuPG (`gpg`)**, offering to install it via `winget install --id GnuPG.GnuPG -e` if
   missing. It resolves the real GnuPG `gpg.exe` explicitly rather than trusting PATH order — Git
   for Windows ships its own MSYS `gpg.exe` that commonly shadows GnuPG's and behaves differently
   under `--pinentry-mode loopback`.
2. **Create the encrypted file** if it doesn't exist yet — prompts for a passphrase (entered twice,
   to catch typos) and the secret value, both via `Read-Host -AsSecureString` so neither is ever
   echoed to the console, logged, or written to disk in plaintext. The passphrase must be at least
   `-MinPassphraseLength` characters (default 12) and contain at least 3 of: uppercase, lowercase,
   digits, symbols — up to 5 attempts before the script gives up. Skipped if the file already
   exists; pass `-Rotate` to force recreating it with a new secret/passphrase.
3. **Decrypt into memory** (never to disk) and **hold it**, serving the secret over a local named
   pipe restricted by ACL to your Windows user account, with a name derived from a hash of the
   encrypted file's full path (so `encryptedSecretFile` values per environment never collide, even
   when they share a filename). This is the only thing the runner ever reads from.

This window must stay open for the secret to remain available — it self-exits after
`-TimeoutMinutes` of inactivity (default 5, resetting on every request), or you can
close it any time to discard the secret immediately. Once the process exits, the secret is gone;
nothing is left on disk.

Use `-EncryptedSecretFile <path>` to target a specific environment's secret file (see
`Get-Help .\scripts\Set-D365ClientSecret.ps1 -Full` for all parameters and examples). Re-run the
script (without `-Rotate`) whenever a run fails with "no secret holder is running" — that error
includes the exact `Start-Process` command to spawn one, since the holder can time out or its
window can get closed between sessions. There is no environment-variable override for the
encrypted file path.

---

## Endpoint walkthroughs

> The blocks below are **simulated console output** ("screenshots") using the fictional
> `contoso-dev` environment and placeholder IDs. Real runs look identical with your own values.

### 1. Recurring import — enqueue

Pushes a file (or `Manifest` data package) into an import recurring job. Returns a **message GUID**.

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'recurring-import-enqueue' `
    -ActivityId      '{A1B2C3D4-E5F6-7890-ABCD-EF1234567890}' `
    -EntityName      'Customer Groups' `
    -PayloadFile     'C:\files\MyImportPayload.txt'
```

```text
[09:12:03.118] Run ID        : 20260115_091203
[09:12:03.126] Profile       : (no profile)
[09:12:03.137] Endpoint type : recurring-import-enqueue
[09:12:03.149] Payload       : C:\files\MyImportPayload.txt (2.41 KB)
[09:12:03.160] Enqueue URL   : https://contoso-dev.sandbox.operations.dynamics.com/api/connector/enqueue/A1B2C3D4-E5F6-7890-ABCD-EF1234567890?entity=Customer%20Groups
[09:12:03.171] Requesting bearer token…
[09:12:03.529] Token obtained in 358 ms (expires_in=3599s)
[09:12:03.544] Sending POST…
[09:12:03.902] Succeeded (HTTP 200, 358ms)

──────────────────────────────────────────────────────
  RUN SUMMARY
──────────────────────────────────────────────────────

Environment                                       Entity          Status Duration (ms) Pass Notes
-----------                                       ------          ------ ------------- ---- -----
https://contoso-dev.sandbox.operations.dynam...   Customer Groups    200           358 ✓    "a1b2c3d4-1111-2222-3333-444455556666"

Results saved to: C:\Users\you\Desktop\enqueue-runs\activityId-A1B2C3D4-...\20260115_091203
```

> Capture the returned GUID (`a1b2c3d4-1111-…`) — it's the **message ID** you feed into
> message‑status and execution‑ID‑lookup. For a data package, enter `Manifest` as the entity name.

---

### 2. Message status

Polls `GetMessageStatus` for a message GUID. Maps the status to its meaning and classifies it as
terminal (success/failure) or in‑progress. Supports optional scheduled rechecks.

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'message-status' `
    -MessageId       'a1b2c3d4-1111-2222-3333-444455556666' `
    -PollIntervalSeconds 15 -PollMaxAttempts 8
```

```text
[09:14:20.044] Run ID        : 20260115_091420
[09:14:20.055] Endpoint type : message-status
[09:14:20.066] Message ID    : a1b2c3d4-1111-2222-3333-444455556666
[09:14:20.078] Status URL    : https://contoso-dev.sandbox.operations.dynamics.com/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetMessageStatus
[09:14:20.090] Requesting bearer token…
[09:14:20.402] Token obtained in 301 ms (expires_in=3599s)
[09:14:20.690] …  Import status: Processing — Import/export operation is in process  (HTTP 200, 286ms)
[09:14:35.998] …  Import status: Processing — Import/export operation is in process  (HTTP 200, 274ms)
[09:14:51.301] ✓  Import status: Processed — Completed successfully  (HTTP 200, 289ms)

──────────────────────────────────────────────────────
  MESSAGE STATUS SUMMARY
──────────────────────────────────────────────────────

Environment                                     MessageId                            Import Status Meaning                 Terminal Attempts Pass
-----------                                     ---------                            ------------- -------                 -------- -------- ----
https://contoso-dev.sandbox.operations.dyna...  a1b2c3d4-1111-2222-3333-444455556666 Processed     Completed successfully  Yes      3        ✓

Results saved to: C:\Users\you\Desktop\enqueue-runs\message-status-contoso-dev\20260115_091420
```

> Polling stops as soon as a **terminal** state is reached. With `-PollIntervalSeconds 0`
> (default), it checks once and reports.

---

### 3. Recurring export — dequeue (+ download + ack)

The outbound flow. `GET /dequeue` returns a JSON **ActivityMessage** descriptor; the skill
downloads the actual export file from its `DownloadLocation`, and with `-AutoAck` posts the
descriptor back to `/ack` to mark the message received — all in one run.

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'recurring-export-dequeue' `
    -ActivityId      '{B2C3D4E5-F6A7-8901-BCDE-F23456789012}' `
    -AutoAck
```

```text
[09:20:10.512] Run ID        : 20260115_092010
[09:20:10.524] Endpoint type : recurring-export-dequeue
[09:20:10.560] Activity ID   : B2C3D4E5-F6A7-8901-BCDE-F23456789012
[09:20:10.571] Dequeue URL   : https://contoso-dev.sandbox.operations.dynamics.com/api/connector/dequeue/B2C3D4E5-F6A7-8901-BCDE-F23456789012
[09:20:10.582] Auto-ack      : Yes
[09:20:10.594] Requesting bearer token…
[09:20:10.851] Token obtained in 255 ms (expires_in=3599s)
[09:20:10.862] Sending GET dequeue…
[09:20:11.140] Dequeued message descriptor in 273ms (file available for download)
[09:20:11.156] Downloading export file… (https://contoso-dev.sandbox.operations.dynamics.com:443/api/connector/download/b2c3d4e5-f6a7-8901-bcde-f23456789012) [auth: bearer]
[09:20:11.452] Downloaded 2975 bytes in 292ms → …\20260115_092010\downloaded_file.bin
[09:20:11.470] Auto-ack: posting the dequeue ActivityMessage back to /ack…
[09:20:11.905] Acknowledged (HTTP 200, 435ms) — message marked received

──────────────────────────────────────────────────────
  DEQUEUE SUMMARY
──────────────────────────────────────────────────────

Environment                                     ActivityId                           Status Duration (ms) Bytes Payload                Downloaded   Acked            Pass
-----------                                     ----------                           ------ ------------- ----- -------                ----------   -----            ----
https://contoso-dev.sandbox.operations.dyn...   B2C3D4E5-F6A7-8901-BCDE-F23456789012    200           273   445 Message (downloadable) 2975 bytes   Yes (HTTP 200)   ✓

Raw dequeue body saved to: …\20260115_092010\dequeue_response.bin
Results saved to: …\20260115_092010
```

The raw dequeue descriptor (`dequeue_response.bin`) looks like:

```json
{
  "CorrelationId": "9f756d4a-a660-46e3-963b-9b7ca2fa87b9",
  "PopReceipt": "AgAAAAMAAAAAAAAAKCy/TOcH3QE=",
  "DownloadLocation": "https://contoso-dev.sandbox.operations.dynamics.com:443/api/connector/download/b2c3d4e5-...?correlation-id=...&blob=...",
  "IsDownLoadFileExist": true,
  "FileDownLoadErrorMessage": null,
  "LastDequeueDateTime": null
}
```

**Empty queue** (nothing to download or ack):

```text
[09:25:02.110] Dequeue returned no message (queue empty) in 188ms
[09:25:02.121] Auto-ack skipped: nothing to acknowledge (queue empty).
```

> Omit `-AutoAck` to dequeue + download only and leave the message on the queue. Remember:
> **un‑acknowledged messages are re‑offered every 30 minutes**, so always ack once you've safely
> consumed the file.

---

### 4. Acknowledgment (standalone)

Use this only when you dequeued in a *separate* earlier run and now want to acknowledge it. The
ack body is the saved `dequeue_response.bin` from that run.

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'acknowledgment' `
    -ActivityId      '{B2C3D4E5-F6A7-8901-BCDE-F23456789012}' `
    -AckBodyFile     '.\...\20260115_092010\dequeue_response.bin'
```

```text
[09:30:32.879] Run ID        : 20260115_093032
[09:30:32.938] Endpoint type : acknowledgment
[09:30:32.950] Activity ID   : B2C3D4E5-F6A7-8901-BCDE-F23456789012
[09:30:32.969] Ack URL       : https://contoso-dev.sandbox.operations.dynamics.com/api/connector/ack/B2C3D4E5-F6A7-8901-BCDE-F23456789012
[09:30:32.983] Ack body file : …\20260115_092010\dequeue_response.bin
[09:30:32.996] Requesting bearer token…
[09:30:33.185] Token obtained in 146 ms (expires_in=3599s)
[09:30:33.219] Sending POST ack (445 bytes, application/json)…
[09:30:33.486] Acknowledged (HTTP 200, 198ms)

──────────────────────────────────────────────────────
  ACK SUMMARY
──────────────────────────────────────────────────────

Environment                                     ActivityId                           Status Duration (ms) Pass Notes
-----------                                     ----------                           ------ ------------- ---- -----
https://contoso-dev.sandbox.operations.dyn...   B2C3D4E5-F6A7-8901-BCDE-F23456789012    200           198 ✓    Message marked received
```

> The `PopReceipt` inside the descriptor is time‑sensitive — acknowledge promptly after dequeuing
> or you may need to dequeue again first.

---

### 5. Execution ID lookup

Resolves the **execution ID** for an enqueued message via `GetExecutionIdByMessageId`
(note the `_messageId` parameter spelling).

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'execution-id-lookup' `
    -MessageId       'a1b2c3d4-1111-2222-3333-444455556666'
```

```text
[09:35:01.044] Run ID        : 20260115_093501
[09:35:01.066] Endpoint type : execution-id-lookup
[09:35:01.078] Message ID    : a1b2c3d4-1111-2222-3333-444455556666
[09:35:01.090] Lookup URL    : https://contoso-dev.sandbox.operations.dynamics.com/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionIdByMessageId
[09:35:01.102] Requesting bearer token…
[09:35:01.435] Token obtained in 333 ms (expires_in=3599s)
[09:35:01.939] Succeeded (HTTP 200, 432ms)

──────────────────────────────────────────────────────
  EXECUTION ID LOOKUP SUMMARY
──────────────────────────────────────────────────────

Environment                                     MessageId                            Status Duration (ms) Pass Result
-----------                                     ---------                            ------ ------------- ---- ------
https://contoso-dev.sandbox.operations.dyn...   a1b2c3d4-1111-2222-3333-444455556666    200           432 ✓    Customer-Groups-Import-2026-01-15T09:12:03-9A8B7C6D5E4F

Results saved to: C:\Users\you\Desktop\enqueue-runs\execution-id-lookup-contoso-dev\20260115_093501
```

> The raw response is an OData string envelope, e.g. `{"value":"Customer-Groups-Import-..."}`.
> An **empty** `value` means the message hasn't been processed into an execution yet (status still
> `Enqueued`). Feed a non‑empty result into execution‑errors.

---

### 6. Execution errors

Lists the errors for a given execution via `GetExecutionErrors` (`executionId` — no underscore).

```powershell
& '.\scripts\Invoke-D365RecurringIntegration.ps1' `
    -EnvironmentPath '.\references\environments\contoso-dev.json' `
    -EndpointType    'execution-errors' `
    -ExecutionId     'Customer-Groups-Import-2026-01-15T09:12:03-9A8B7C6D5E4F'
```

```text
[09:36:10.708] Run ID        : 20260115_093610
[09:36:10.764] Endpoint type : execution-errors
[09:36:10.775] Execution ID  : Customer-Groups-Import-2026-01-15T09:12:03-9A8B7C6D5E4F
[09:36:10.801] Errors URL    : https://contoso-dev.sandbox.operations.dynamics.com/data/DataManagementDefinitionGroups/Microsoft.Dynamics.DataEntities.GetExecutionErrors
[09:36:10.814] Requesting bearer token…
[09:36:11.147] Token obtained in 333 ms (expires_in=3599s)
[09:36:11.705] Succeeded (HTTP 200, 432ms)

──────────────────────────────────────────────────────
  EXECUTION ERRORS SUMMARY
──────────────────────────────────────────────────────

Environment                                     ExecutionId                                              Status Duration (ms) Pass Result
-----------                                     -----------                                              ------ ------------- ---- ------
https://contoso-dev.sandbox.operations.dyn...   Customer-Groups-Import-2026-01-15T09:12:03-9A8B7C6D5E4F    200           432 ✓    []
```

> A `value` of `"[]"` means the execution completed without errors. A failed import returns a JSON
> array of error message strings here.

---

## Run artifacts

Every run writes to `…\<partition>\<yyyyMMdd_HHmmss>\`:

| File | Contents |
|---|---|
| `result.json` | Structured result: status, timing, redacted headers, body/preview, and endpoint‑specific fields (download/ack details for exports) |
| `response_body.txt` | Human‑readable body (or descriptor preview for dequeue) |
| `run.log` | The timestamped console log |
| `dequeue_response.bin` | *(dequeue only)* the raw ActivityMessage descriptor — reuse as a standalone `-AckBodyFile` |
| `downloaded_file.bin` | *(dequeue only)* the actual exported file fetched from `DownloadLocation` |

The partition folder is the `profileId` (when a profile is used) or
`activityId-<id>` / `<endpointType>-<host>` otherwise, so **body diffs only ever compare runs of
the same profile**.

---

## Platform notes & gotchas

- **Ack body & Content‑Type.** `/ack` deserializes its body into an `ActivityMessage` object, so
  the dequeue descriptor must be POSTed as **`application/json`**. Sending it as
  `application/octet-stream` (or omitting the type) returns
  `HTTP 400 "ActivityMessage was not specified in the body."` The skill handles this automatically.
- **Dequeue returns a descriptor, not the file.** On sandbox/load‑balanced environments, `/dequeue`
  returns a JSON `ActivityMessage` with a `DownloadLocation` URL rather than the raw package; the
  actual file is a second `GET`. The skill downloads it for you. (One‑box environments may return
  the package bytes directly — the skill handles both.)
- **30‑minute redelivery.** An un‑acknowledged message is offered again every 30 minutes. Always
  ack after a successful download. `LastDequeueDateTime` is blank on the first dequeue.
- **HTTP vs HTTPS.** In load‑balanced environments the dequeue/download links may come back as
  `http://`; switch to `https://` if your client enforces TLS.
- **Blob retention.** Files remain in blob storage for 7 days, then are deleted automatically.
- **PU64 batch change.** Recurring jobs now create a child runtime job (`Job2`); custom tasks using
  `SysIntegrationActivityBatch`/`...BatchTask` must attach to `Job2`, not `Job1`.

---

## Security

- The client secret is **GPG symmetrically encrypted (AES256) at rest** (`encryptedSecretFile`,
  default `%USERPROFILE%\.d365fo\D365_CLIENT_SECRET.gpg`) and never asked for in chat or written to
  any artifact. There is no environment-variable override for the encrypted file path.
- The runner script **never invokes gpg, handles the passphrase, or writes the secret to disk**.
  Decryption happens only inside `scripts/Set-D365ClientSecret.ps1`'s own process (started in its
  own interactive console — see above), which holds the decrypted secret in memory and serves it
  over a local named pipe, ACL-restricted to the current Windows user, with a name derived from a
  hash of the encrypted file's full path. The runner only ever connects as a pipe client to read the
  secret for one request at a time; if no holder answers, the runner throws with the exact
  `Start-Process` command to spawn one.
- Nothing is ever written to disk in plaintext — not the passphrase, not the decrypted secret. The
  only artifact at rest is the GPG-encrypted file itself.
- Closing the holder's window (or letting it time out — default 5 minutes of inactivity) discards
  the secret immediately; there is no leftover temp file to clean up.
- `Set-D365ClientSecret.ps1` never echoes the passphrase or the decrypted secret value to the console.
- `Set-D365ClientSecret.ps1` pins the real GnuPG `gpg.exe` explicitly rather than trusting PATH
  order, since Git for Windows ships its own MSYS `gpg.exe` that can shadow it, and offers to
  install gpg via `winget install --id GnuPG.GnuPG -e` if it's missing.
- `Authorization` (and `x-ms-token`) headers are **redacted** in every saved `result.json`, and the
  `DownloadLocation` is logged with its query string (correlation ID / blob SAS params) stripped.
- **Treat run folders as sensitive.** `dequeue_response.bin` and `result.json` still contain the full
  `DownloadLocation` URL (the descriptor is needed verbatim for `/ack`), and `downloaded_file.bin` is
  real exported data. Don't commit or share run‑output folders.
- The bearer token is **only attached to a `DownloadLocation` on the same AOS host** as the base URL;
  off‑host links (e.g. Azure blob SAS URLs) are fetched without the token so it can't leak.
- Run profiles store **no auth fields** — only endpoint, activity ID, entity name, and environment
  ID. Connection/auth lives in the environment file.
- If you version‑control this skill, consider excluding `references/environments/` and
  `references/prior-runs/` so tenant/client IDs and encrypted secret-file paths aren't committed.

---

## References

- Microsoft Learn — [Recurring integrations](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/data-entities/recurring-integrations)
- Microsoft Learn — [Process and consume data packages](https://learn.microsoft.com/en-us/dynamics365/fin-ops-core/dev-itpro/lcs-solutions/process-data-packages-lcs-solutions)
- Microsoft Learn — [How to: Use Data Protection](https://learn.microsoft.com/en-us/dotnet/standard/security/how-to-use-data-protection)
- `SKILL.md` in this folder — the authoritative interview/flow spec Copilot follows.
