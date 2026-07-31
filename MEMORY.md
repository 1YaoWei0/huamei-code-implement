# Persistent Decisions

- The framework is generic and domain-neutral.
- The workflow has six role agents: `requirement-analysis`, `architecture`, `development`, `code-review`, `testing`, and `documentation`, run in that order.
- A separate coordinator agent is intentionally omitted; `scripts\run-agents.ps1` coordinates the sequence.
- JSON configuration is used initially because PowerShell supports it natively through `ConvertFrom-Json`.
- Generated run outputs belong in `.copilot-runs\` and should not be committed.
- Only the `documentation` step is granted `shell`/`write` tool access (via a per-step `allowedTools` override in `workflow.config.json`); all other steps remain advisory/read-only. `scripts\test-agents.ps1` enforces this invariant.
- The `documentation` agent pushes knowledge-base entries to the external repository `https://github.com/Huameisoft/d365-memory` (an Obsidian-vault-style knowledge base with `src/content/{cases,patterns,decision-records,runbooks}`, `src/index/*.yaml`, and `src/templates/schema.yaml` as the canonical front-matter schema — not a code repo).
- The documentation agent's access strategy is **MCP-first with a local `git`/`gh` fallback**: it must check at runtime whether GitHub MCP write tools (branch/file/PR creation) are available for `Huameisoft/d365-memory`; if so it uses them exclusively (no local clone), otherwise it clones the repo locally and uses `git`/`gh` CLI to commit, push, and open a PR. This decision was made because the actual GitHub MCP tool set available to a `copilot --agent documentation` run depends on the end user's own MCP server configuration and cannot be guaranteed by this framework.
- Entry-type classification (`case`/`pattern`/`decision_record`/`runbook`) is left to the documentation agent's judgment per run, following d365-memory's own classification/deduplication rules rather than a fixed mapping in this framework.

