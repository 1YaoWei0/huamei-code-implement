# Agent Catalog

This repository uses four generic custom agents. The PowerShell orchestrator coordinates them directly; there is no separate coordinator agent.

## Agents

| Agent | Responsibility | Output |
| --- | --- | --- |
| `requirement-analysis` | Clarifies goals, assumptions, constraints, risks, and acceptance criteria. | Structured requirement analysis markdown. |
| `architecture` | Designs implementation approach, interfaces, data flow, and tradeoffs. | Structured architecture plan markdown. |
| `development` | Proposes concrete implementation steps and code-level changes. | Structured development plan or implementation notes markdown. |
| `testing` | Designs validation strategy and checks results against requirements. | Structured test and validation markdown. |

## Collaboration contract

Each agent receives the original task context and the accumulated output from earlier workflow steps. Agents should:

1. Stay within their role.
2. Produce concise structured markdown.
3. Call out assumptions and blockers clearly.
4. Avoid making unrelated changes.
5. Preserve outputs that downstream agents can consume.

