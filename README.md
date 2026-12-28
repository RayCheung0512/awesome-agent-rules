# Universal Agent Rules

**Short, failure-focused instructions for Claude Code, Codex CLI, OpenCode, and Cursor.**

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=for-the-badge)](LICENSE) [![GitHub Stars](https://img.shields.io/github/stars/RayCheung0512/awesome-agent-rules?style=for-the-badge&logo=github)](https://github.com/RayCheung0512/awesome-agent-rules) [![Issues and PRs](https://img.shields.io/github/issues/RayCheung0512/awesome-agent-rules?style=for-the-badge&label=issues%20%26%20PRs)](https://github.com/RayCheung0512/awesome-agent-rules/issues) [![Last Commit](https://img.shields.io/github/last-commit/RayCheung0512/awesome-agent-rules?style=for-the-badge&logo=git)](https://github.com/RayCheung0512/awesome-agent-rules/commits/main)

## Quick start: clone, inspect, run

Run these from the project that should receive the rules:

```bash
git clone https://github.com/RayCheung0512/awesome-agent-rules.git ~/awesome-agent-rules
less ~/awesome-agent-rules/scripts/sync-rules.sh
~/awesome-agent-rules/scripts/sync-rules.sh fix-bug-minimal-diff CLAUDE.md
```

On a fresh project, the last command prints `Wrote CLAUDE.md: base-universal + fix-bug-minimal-diff (32 lines)`. Swap in any prompt below, or use `AGENTS.md` / `.cursor/rules`. Add a stack with `--stack rust`, for example `~/awesome-agent-rules/scripts/sync-rules.sh --stack rust no-invented-apis CLAUDE.md`.

Existing differing targets are backed up as `<target>.bak.XXXXXX` with a warning before replacement. Identical files stay unchanged; symlink targets are refused.

## Choose one prompt

| If the agent is about to… | Pick this prompt | It targets |
| --- | --- | --- |
| turn a bug fix into a rewrite | [`fix-bug-minimal-diff`](prompts/fix-bug-minimal-diff.md) | guesses, collateral edits, missing regression tests |
| use an API you have not verified | [`no-invented-apis`](prompts/no-invented-apis.md) | hallucinated labels, flags, signatures, config keys |
| edit files before understanding scope | [`plan-before-editing`](prompts/plan-before-editing.md) | premature writes, hidden assumptions, scope creep |
| refactor without a behavior contract | [`refactor-safely`](prompts/refactor-safely.md) | behavior drift, broken contracts, oversized diffs |
| accept tests that cannot catch the bug | [`write-real-tests`](prompts/write-real-tests.md) | tautologies, shallow mocks, missing failure paths |
| dump context instead of the answer | [`cut-token-waste`](prompts/cut-token-waste.md) | recaps, echoed files, filler, unnecessary logs |

## What changes in practice

For a button that should add two but only adds one, [![`fix-bug-minimal-diff`](prompts/fix-bug-minimal-diff.md)](examples/before-after.md) is meant to keep the response near the failing line:

```diff
-    setCount(count + 1);
-    setCount(count + 1);
+    setCount(current => current + 2);
```

The intended result is one production edit plus a focused regression test, without a new reducer, hook, history API, or memoization layer. These are teaching illustrations; measured results are below.

**Read more:** [Evaluation](#evaluation-and-evidence) · [Glossary](#terms-in-plain-english) · [Compatibility](#cross-agent-compatibility) · [Stacks](#optional-language-add-ons) · [Context budgets](#context-budgets-and-active-cursor-cost) · [Release verification](#release-verification) · [Contributing](#contributing-and-roadmap)

## Evaluation and evidence

The committed 18-run pilot is a **harness smoke test**, not proof that prompts improve model behavior. On 2026-12-28, Codex CLI `0.180.0-alpha.5.1` requested model `deepseek-flash` ran three trials per task and arm:

| Task | No prompt | Short generic prompt | Repository prompt |
| --- | --- | --- | --- |
| Counter bug | 3/3 pass; 3.33 changed lines | 3/3; 3.67 | 3/3; 5.33 total including one added regression test; 3.33 production |
| Version-sensitive Python timestamp API | 3/3; 3 lines; no unavailable API | 3/3; 2 lines; none | 3/3; 2 lines; none |

The repository prompt did not beat the generic baseline on passes, produced a larger total bug-fix diff in one trial that added a six-line test, tied generic on the API task, and reported higher cumulative token use on both tasks. Those totals include repeated cached context and tool loops, not one-file size.

Raw sanitized responses, event logs, diffs, tests, and metrics are in [the full pilot report](evaluation/results/deepseek-flash-2026-12-28/REPORT.md). The pilot covers only two prompts and one configured model. [`benchmark-plan.json`](evaluation/benchmark-plan.json) pre-registers harder tasks for all six prompts, a Rust borrow/async fixture, and additional named model slots; they are not reported as completed until raw runs exist.

The [runner](evaluation/run.py) creates fresh temporary Git fixtures and compares no prompt, a short generic `AGENTS.md`, and the generated repository `AGENTS.md`. Re-run into a new directory:

```bash
python3 evaluation/run.py --model deepseek-flash --trials 3 --output evaluation/results/my-rerun
```

It requires Python 3.9+, Node.js, Git, and an authenticated Codex CLI. [`fingerprint.py`](evaluation/fingerprint.py) binds the committed evidence to SHA-256 hashes of the tested rules, fixtures, runner, CLI executable, and canonical model configuration. CI rejects stale evidence if one of those inputs changes.

## Terms in plain English

| Term | Plain meaning |
| --- | --- |
| **MDC frontmatter** | YAML between `---` lines in a Cursor `.mdc` rule. `description` explains it; optional `globs` selects files; `alwaysApply` controls unconditional loading. |
| **Glob** | A file-path pattern such as `**/*.rs`. |
| **Symlink** | A shortcut path pointing to another file. The script refuses to overwrite it. |
| **Arm** | One comparison group in an experiment, such as no prompt or repository prompt. |
| **Fixture** | A small temporary project and tests that give every arm the same task. |
| **Cached context** | Previously sent prompt/tool text a provider reuses without recomputing all of it; it still appears in reported token totals. |
| **Tokenizer** | The model-specific component that splits text into tokens; different models split text differently. |
| **Deterministic archive** | The same commit produces byte-identical output because timestamps and names are normalized. |
| **Pinned dependency** | A dependency fixed by version plus an immutable hash or full commit SHA rather than a movable tag. |
| **Characterization / regression test** | A characterization test records existing behavior before refactoring; a regression test fails on the old bug and passes after the fix. |
| **Borrow checker / RAII / actor isolation** | Rust's ownership and reference checks; C++ lifetime-bound cleanup; Swift's boundary protecting mutable state from conflicting access. |

## Cross-agent compatibility

| Agent | Native location | Generated target | Loading behavior |
| --- | --- | --- | --- |
| Claude Code | `CLAUDE.md` | `CLAUDE.md` | Project instructions at repository root. |
| Codex CLI / OpenCode | `AGENTS.md` | `AGENTS.md` | Repository guidance at project root. |
| Cursor | `.cursor/rules/*.mdc` | `base.mdc`, `<prompt>.mdc`, optional `<stack>.mdc` | Base is `alwaysApply: true`. Task and stack rules are `alwaysApply: false`. |

Cursor task and stack rules are separate, so the base is not duplicated. `cut-token-waste` and `plan-before-editing` are non-file-specific: they have a description but **no `globs`**, making them Agent Requested instead of automatically attached to every file. Code-aware task rules use a documented common preset covering common source/config extensions. Override it with:

```bash
AWESOME_AGENT_RULES_GLOB_PRESET=all ~/awesome-agent-rules/scripts/sync-rules.sh no-invented-apis .cursor/rules
AWESOME_AGENT_RULES_CODE_GLOBS='**/*.ex,**/*.exs,mix.exs' ~/awesome-agent-rules/scripts/sync-rules.sh fix-bug-minimal-diff .cursor/rules
```

Existing unrelated Cursor rules are untouched; differing generated files are backed up.

## Optional language add-ons

| Stack | File | Focus |
| --- | --- | --- |
| Rust | [`rust.md`](stacks/rust.md) | Cargo versions, borrow-checker wrappers, signatures, `.await` guards, unsafe code |
| Python | [`python.md`](stacks/python.md) | versions, signatures, async boundaries, exceptions, resources |
| TypeScript + React | [`typescript-react.md`](stacks/typescript-react.md) | installed types/exports, state/effects, casts, UI regressions |
| SwiftUI | [`swiftui.md`](stacks/swiftui.md) | availability, state ownership, actor isolation, identity, UI states |
| C++ | [`cpp.md`](stacks/cpp.md) | standards, lifetimes, RAII, undefined behavior, sanitizers |

Rust stays at 11 lines and 179 words. It bans clones and mutation/synchronization wrappers such as `Arc<Mutex<_>>` or `Rc<RefCell<_>>` used only to silence borrow, lifetime, or `Send` errors; unrequested public signature/lifetime changes; non-`Send` guards or borrows across `.await` or spawned tasks; and `unsafe impl Send/Sync` to silence diagnostics. Spawned futures must satisfy `Send + 'static`.

## Context budgets and active Cursor cost

The sync script enforces line and word ceilings before writing: base 15/175; prompt 34/275; stack 20/180; merged Markdown 49/600; Cursor base 20/180; each scoped Cursor rule 35/320.

The following are measured current sizes using `o200k_base` from locked `tiktoken 0.9.0`. They describe that tokenizer, not exact universal model limits.

| Artifact | Lines | Words | `o200k_base` tokens |
| --- | ---: | ---: | ---: |
| Source base | 13 | 143 | 184 |
| Markdown base + prompt (6) | 32 | 362–397 | 469–525 |
| Markdown base + prompt + stack (30) | 44 | 504–576 | 665–806 |
| Cursor `base.mdc` (always on) | 19 | 159 | 210 |
| Cursor scoped task rules (6) | 23–24 | 232–268 | 304–523 |
| Cursor scoped stack rules (5) | 17 | 154–193 | 237–315 |

**Active-context budget:** always-on base **210 tokens**; worst scoped task `no-invented-apis` **523**; worst scoped stack `rust` **315**; worst-case task + stack **838**; overloaded maximum with always-on base **1,048 tokens**. CI enforces ceilings of 220 always-on, 525 per task, 320 per stack, 850 scoped combined, and 1,050 active maximum under this named tokenizer. This is a proxy, not an exact count for every Cursor model.

Per-rule values are in [`context-metrics.json`](evaluation/context-metrics.json). CI installs the hash-locked dependencies from [`requirements-tokenizer.txt`](requirements-tokenizer.txt) and rejects changed metrics or budget overruns.

## Release verification

Pushing a `v*` tag runs the release workflow: repository checks, deterministic `git archive | gzip -n` build, `SHA256SUMS` verification, GitHub build-provenance attestation, then upload of `awesome-agent-rules-<tag>.tar.gz` and `SHA256SUMS` to the same GitHub Release. Actions are pinned to full commit SHAs; tokenizer dependencies are fixed by version and PyPI SHA-256 hashes.

Download and verify both checksum integrity and build provenance:

```bash
mkdir -p release-download
gh release download --repo RayCheung0512/awesome-agent-rules --pattern 'awesome-agent-rules-*.tar.gz' --pattern SHA256SUMS --dir release-download
cd release-download
sha256sum -c SHA256SUMS
# macOS: shasum -a 256 -c SHA256SUMS
gh attestation verify awesome-agent-rules-v1.0.0.tar.gz --repo RayCheung0512/awesome-agent-rules
```

Replace the example filename with the downloaded tag. Attestations establish which repository workflow built the archive; they are stronger provenance than a checksum generated inside that same workflow. Assets exist only after a tag workflow succeeds.

The sync script refuses the default mutable `main` in remote mode unless `AWESOME_AGENT_RULES_ALLOW_UNPINNED=1` is explicitly set. Use a reviewed clone or pin `AWESOME_AGENT_RULES_RAW_BASE` to a reviewed tag/full commit.

## Contributing and roadmap

If these rules or the harness help, [star the repository](https://github.com/RayCheung0512/awesome-agent-rules); report gaps through [the rule-gap form](https://github.com/RayCheung0512/awesome-agent-rules/issues/new?template=rule-gap.yml) or propose a prompt through [the new-prompt form](https://github.com/RayCheung0512/awesome-agent-rules/issues/new?template=new-prompt.yml). Run `./scripts/check-rules.sh`; read [CONTRIBUTING.md](CONTRIBUTING.md) for budgets, evaluation rules, and the PR checklist.

- **Now:** publish the first attested tag, keep evidence fingerprints current, and expand harder pre-registered evaluations across available named models.
- **Next:** complete Rust and all remaining prompt fixtures, add independent reviewers to scoring, and publish negative as well as positive trials.
- **Later:** accept community evaluation fixtures and a machine-readable prompt catalog.

[Star history chart](https://star-history.com/#RayCheung0512/awesome-agent-rules&Date)
