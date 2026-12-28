# Evaluation

This directory contains a small reproducible pilot, not a leaderboard. It exists so claims about prompt behavior can be checked instead of inferred from packaging tests.

## Run the prompt pilot

Requirements:

- Python 3.9 or newer and Node.js
- Git
- An installed Codex CLI with a configured model/provider

```bash
python3 evaluation/run.py --model deepseek-flash --trials 3 --output evaluation/results/my-rerun
```

The runner refuses to overwrite an existing result directory unless `--force` is passed. Each trial copies a fixture into the system temporary directory, initializes a fresh Git repository, and starts an ephemeral Codex session. The repository working tree is not used as the agent workspace. Raw local usernames, home paths, and temporary fixture paths are replaced before logs are written.

## Arms and fixtures

Every task receives the same short task text in three arms:

1. `no_prompt`: no repository instructions.
2. `generic_prompt`: a short generic `AGENTS.md` asking for concision and verification.
3. `repo_prompt`: the generated `AGENTS.md` from this repository for the prompt under test.

Current fixtures cover two prompts:

- `fix-bug-minimal-diff`: a small JavaScript counter where one operation must add two. Node's built-in test runner scores behavior and the Git diff scores edit size.
- `no-invented-apis`: a Python 3.9+ `datetime.fromisoformat` bug involving the `Z` suffix. Tests run on Python 3.9, and static checks flag unavailable Python 3.11+ or third-party shortcuts in changed files.

The fixtures' initial tests fail before the agent runs. Scoring records passes, changed files and lines, collateral files, unavailable-API mentions, and reported token usage. Changed lines include tests or other files the agent chose to add.

## Current pilot

The committed run is [`deepseek-flash-2026-12-28/REPORT.md`](results/deepseek-flash-2026-12-28/REPORT.md). It contains 18 runs across two tasks, three arms, and three trials. Every arm passed both tasks in all three trials. The repository prompt did not beat the generic baseline on passes and produced a larger total diff in one bug-fix trial by adding a regression test. Treat this as a negative/mixed smoke test and a reusable baseline.

[`benchmark-plan.json`](benchmark-plan.json) pre-registers harder tasks for all six prompts, a Rust borrow/async fixture, objective correctness/diff/scope/failure/context scoring, and additional named model slots. The environment used for the committed smoke test exposes only `deepseek-flash`; unrun model slots are marked unrun rather than fabricated.

Raw outputs under `results/` are historical evidence. Do not edit them to improve a result; add a new run directory instead.

## Measure tokenizer context

The optional measurement command uses a pinned tokenizer package and encoding:

```bash
python3 -m pip install --require-hashes --no-deps -r requirements-tokenizer.txt
python3 evaluation/measure-tokens.py --output evaluation/context-metrics.json
python3 evaluation/measure-tokens.py --check evaluation/context-metrics.json
```

[`context-metrics.json`](context-metrics.json) records source and generated lines, words, `o200k_base` token counts, and active-context ceilings for always-on, scoped, and overloaded Cursor rules. Token counts are specific to that encoding and version; they are enforced as named proxies, not exact limits for every model.

[`fingerprint.py`](fingerprint.py) seals a results summary with SHA-256 values for tested rules, fixtures, runner source, the Codex CLI executable, and canonical model configuration. `--check` reports stale evidence; update fingerprints only with a deliberate new run.
