# Persistent Decisions

- The framework is generic and domain-neutral.
- The workflow has four role agents: `requirement-analysis`, `architecture`, `development`, and `testing`.
- A separate coordinator agent is intentionally omitted; `scripts\run-agents.ps1` coordinates the sequence.
- JSON configuration is used initially because PowerShell supports it natively through `ConvertFrom-Json`.
- Generated run outputs belong in `.copilot-runs\` and should not be committed.

