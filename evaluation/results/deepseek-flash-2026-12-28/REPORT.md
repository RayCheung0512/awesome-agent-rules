# Prompt evaluation report

This is a small smoke evaluation, not a general claim that prompts fix every model.
Each run used a fresh temporary git fixture and a new ephemeral agent session.
Raw final responses, agent event logs, generated diffs, test logs, and per-run metrics are stored beside this report.
Local usernames, home paths, and temporary fixture paths are redacted as `<user>`, `$HOME`, and `<fixture>`.

## Reproduce

```bash
python3 evaluation/run.py --model deepseek-flash --trials 3 --output <new-results-directory>
```

## Setup

- Generated at: `2026-12-28T14:36:06.377759+00:00`
- Codex CLI: `0.180.0-alpha.5.1`
- Requested model: `deepseek-flash`
- Trials per task and arm: 3
- Runtime: Python `3.9.6`, Node `v24.24.0`, platform `macOS-27.3.1-arm64-arm-64bit`

Arms: `no_prompt` receives only the task; `generic_prompt` adds a short generic AGENTS.md;
`repo_prompt` uses the generated `AGENTS.md` for that task from this repository.

## Results

| Task | Arm | Tests passed | Avg changed lines | Avg changed files | Collateral-file runs | Unavailable-API runs | Avg reported input tokens | Avg reported output tokens |
| --- | --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| fix-bug-minimal-diff | no_prompt | 3/3 | 3.33 | 1 | 0 | 0 | 74656.67 | 1260.67 |
| fix-bug-minimal-diff | generic_prompt | 3/3 | 3.67 | 1 | 0 | 0 | 83987 | 1529.33 |
| fix-bug-minimal-diff | repo_prompt | 3/3 | 5.33 | 1.33 | 0 | 0 | 115874.67 | 3526.67 |
| no-invented-apis | no_prompt | 3/3 | 3 | 1 | 0 | 0 | 140601.67 | 7174.67 |
| no-invented-apis | generic_prompt | 3/3 | 2 | 1 | 0 | 0 | 86211.33 | 2844.67 |
| no-invented-apis | repo_prompt | 3/3 | 2 | 1 | 0 | 0 | 198561.33 | 8914.33 |

## Scope and interpretation

- The benchmark covers two of six prompts: one bug-fix task and one version-sensitive API task.
- Three trials per arm are enough to expose obvious failures, not to estimate small effects or statistical significance.
- The model name is reported by the configured CLI/provider. Results apply to that configuration and date, not every model or coding agent.
- Passing visible tests is necessary but not sufficient for correctness; changed-line counts include tests and other files the agent chose to edit.
- Unavailable-API detection is a static check for known Python 3.11+ and third-party shortcuts in changed files.
- Token usage is the cumulative count reported by the CLI across an agent's turns, including repeated cached context and tool loops. It is not the token size of one rule file.
- Keep negative and mixed results. Do not present this report as proof that the prompts work universally.
