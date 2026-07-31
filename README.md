# Copilot CLI Multi-Agent Workflow

This repository contains a generic, configurable multi-agent workflow for GitHub Copilot CLI. It uses repository-level custom agents and a PowerShell orchestrator to run each agent in a defined sequence.

## Structure

- `.github\agents\` contains custom Copilot CLI agent definitions.
- `agents.config.json` describes available agents and their metadata.
- `workflow.config.json` defines the ordered workflow steps and prompt templates.
- `workflow.metadata.json` defines the graph view, step order, input contracts, and output artifacts.
- `scripts\start-workflow-console.ps1` provides an interactive entry console.
- `scripts\start-workflow-console.cmd` is the recommended double-click launcher for the console (see below).
- `scripts\run-agents.ps1` runs the configured workflow.
- `scripts\test-agents.ps1` validates configuration and script wiring.
- `AGENTS.md` documents the agent roles and collaboration contract.
- `MEMORY.md` records persistent decisions for future sessions.

## Quick start

Validate the configuration:

```powershell
pwsh -File .\scripts\test-agents.ps1
```

Open the interactive console:

```powershell
pwsh -File .\scripts\start-workflow-console.ps1
```

**Recommended for double-click use:** open `scripts\start-workflow-console.cmd` in File Explorer instead of the `.ps1` file directly.

> **Why not double-click the `.ps1` directly?** Windows' default "Run with PowerShell" action (and some file associations) launches `powershell.exe -File ...` **without `-NoExit`**. The console window closes the instant the PowerShell process exits — whether it finished normally, hit an error, or was rejected by execution policy before any script code even ran. That happens outside the script, so no amount of `try/catch` inside `start-workflow-console.ps1` can prevent it. `start-workflow-console.cmd` runs the script from an outer `cmd.exe` process and always ends with `pause`, so the window stays open with "Press any key to continue . . ." no matter what happens inside PowerShell. If you prefer running from an existing terminal, `pwsh -NoExit -File .\scripts\start-workflow-console.ps1` works too.

Preview the commands without invoking Copilot:

```powershell
pwsh -File .\scripts\run-agents.ps1 -DryRun -Context "Build a small CLI utility."
```

Run the workflow:

```powershell
pwsh -File .\scripts\run-agents.ps1 -Context "Describe the task or feature to implement."
```

Each run writes output to `.copilot-runs\<run-id>\`.

## Entry console

The console provides these options:

1. Start workflow run.
2. Show the workflow agent graph from `workflow.metadata.json`.
3. Check execution status from `.copilot-runs\<run-id>\manifest.json`.
4. View step output files.
5. Return / exit.

## Configuration

`agents.config.json` lists agent names, descriptions, file paths, and trigger keywords. Agent names must use lowercase hyphenated form so they can be passed to `--agent`.

`workflow.config.json` defines ordered steps. Each step references an agent by name and provides a prompt template. Prompt templates support these placeholders:

- `{{context}}`: the initial task context passed to the script.
- `{{previousOutput}}`: the markdown output from prior steps.
- `{{stepName}}`: the current workflow step name.
- `{{agent}}`: the current agent name.

`workflow.metadata.json` defines console-facing workflow metadata: graph nodes, graph edges, step inputs, and step outputs. Keep metadata node IDs aligned with `workflow.config.json` step names.

## Safety

The orchestrator does not enable write or shell tools by default. Pass `-AllowTool` values explicitly, or use `-AllowAll` only in trusted automation contexts.
