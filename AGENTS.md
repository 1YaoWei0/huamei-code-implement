# Agent Catalog

This repository uses six generic custom agents. The PowerShell orchestrator coordinates them directly; there is no separate coordinator agent.

## Agents

| Agent | Responsibility | Output | Tool access |
| --- | --- | --- | --- |
| `requirement-analysis` | Clarifies goals, assumptions, constraints, risks, and acceptance criteria. | Structured requirement analysis markdown. | Advisory / read-only |
| `architecture` | Designs implementation approach, interfaces, data flow, and tradeoffs. | Structured architecture plan markdown. | Advisory / read-only |
| `development` | Proposes concrete implementation steps and code-level changes. | Structured development plan or implementation notes markdown. | Advisory / read-only |
| `code-review` | Reviews the proposed changes for correctness, security, and consistency with the architecture. | Findings by severity plus a pass/fail recommendation. | Advisory / read-only |
| `testing` | Designs validation strategy and checks results against requirements. | Structured test and validation markdown. | Advisory / read-only |
| `documentation` | Turns the completed run into knowledge-base entries and pushes them to `Huameisoft/d365-memory`. | Entry summary plus a pull request URL (or failure reason). | `shell`, `write` (and GitHub MCP write tools when available) |

Workflow order: `requirement-analysis -> architecture -> development -> code-review -> testing -> documentation`.

## Collaboration contract

Each agent receives the original task context and the accumulated output from earlier workflow steps. Agents should:

1. Stay within their role.
2. Produce concise structured markdown.
3. Call out assumptions and blockers clearly.
4. Avoid making unrelated changes.
5. Preserve outputs that downstream agents can consume.

The `documentation` agent is the only agent expected to have `shell`/`write` tool access; all other
agents remain advisory/read-only by default (`workflow.config.json` and `scripts\test-agents.ps1` enforce
this). It is designed to be **MCP-first with a local `git`/`gh` fallback**: it checks its own tool set at
runtime for GitHub MCP write tools before falling back to a local clone. See the README's
"Documentation / knowledge push" section for details.

