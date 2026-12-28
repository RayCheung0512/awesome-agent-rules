# Contributing to Universal Agent Rules

The goal is a small set of prompts an agent can read in seconds and apply immediately. Contributions that address a concrete failure or cut context waste are welcome.

## The quality bar

Every added or changed prompt must meet all four tests:

1. **It targets one failure mode.** Name the recurring hallucination, over-engineering pattern, unsafe edit, weak test, or context waste it addresses.
2. **It gives the agent checkable behavior.** Use imperative instructions with a clear action, object, and verification step.
3. **It works across languages.** Keep task behavior in `prompts/`; language-specific hazards belong in an optional file under `stacks/`.
4. **It pays for its words.** Delete any bullet that does not materially improve correctness, safety, or context efficiency.

Reject generic filler such as "write clean code", "follow best practices", "be careful", or "think step by step". Avoid personal style preferences, mandatory new tools, agent-specific syntax, secrets, and placeholders inside prompt files.

## Add a prompt in under two minutes

1. Fork the repository and edit your fork on GitHub, or clone it locally.
2. Copy the closest prompt, then replace its title and bullets with one new failure mode:

   ```bash
   cp prompts/no-invented-apis.md prompts/verify-dependency-upgrades.md
   ```

3. Keep the same shape: one `#` title, short `##` sections, and imperative `-` bullets. Aim for 18 lines with only the bullets needed, then check lines and words with `wc -l -w prompts/verify-dependency-upgrades.md`.
4. Run the local gate. It validates every prompt/stack/target combination, line and word budgets, generated Cursor frontmatter, relative links, and leftover placeholders:

   ```bash
   ./scripts/check-rules.sh
   ```

5. Preview one generated target if useful. The sync script rejects over-budget inputs before writing:

   ```bash
   ./scripts/sync-rules.sh verify-dependency-upgrades CLAUDE.md
   ```

6. Add the file to the **What broke? Grab this prompt** table in [README.md](README.md). If you add a stack, update its table row and the Cursor metadata in `scripts/sync-rules.sh`. Regenerate [`evaluation/context-metrics.json`](evaluation/context-metrics.json) after changing a bundled prompt, base, or stack.
7. Add or update a fixture under `evaluation/fixtures/` when the behavior can be scored objectively. Report negative and mixed outcomes as well as wins.
8. Open a pull request. The template appears automatically; explain what failure the prompt targets, report the check results, and tick the checklist. No issue is required first.

## Hard limits

The sync script enforces these limits before writing. Line caps are strict; word caps use `wc -w` as a tokenizer-independent proxy for context size.

| Artifact | Line cap | Word cap | Current files |
| --- | ---: | ---: | --- |
| `base-universal.md` | 15 | 175 | 13 lines, 143 words |
| Each task prompt | 34 | 275 | 18 lines, 219–254 words |
| Each optional stack | 20 | 180 | 11 lines, 142–179 words |
| Merged Markdown target | 49 | 600 | 32 lines/362–397 words alone; 44 lines/504–576 words with a stack |
| Cursor `base.mdc` | 20 | 180 | 19 lines, 159 words including frontmatter |
| Cursor scoped `.mdc` rule | 35 | 320 | 23–24-line task or 17-line stack rule including frontmatter |

Additional constraints:

- **One failure per prompt:** do not bundle planning, refactoring, tests, and output style into one file.
- **Language-agnostic prompts:** a stack-specific rule belongs in an optional add-on and must not bypass the merged budget.
- **Plain Markdown everywhere:** prompts and stacks contain no agent-specific syntax, placeholders, secrets, or emojis. The script supplies Cursor frontmatter.
- **Scoped Cursor output:** `base.mdc` stays always-on. Every task and stack rule emitted by the script must remain `alwaysApply: false` with a relevant description and globs. Never merge these into one always-on project rule.
- **No silent replacement:** keep the backup-before-overwrite behavior and warnings in `scripts/sync-rules.sh`. Preserve unrelated existing Cursor rules.

## Improve a prompt, stack, base, or script

For a prompt fix, show the task, the observed failure, and how the revised wording should change behavior. Label hand-written examples as illustrative. Present them as evidence only when you include reproducible runs with a named agent/model version, raw outputs, and a baseline.

For a stack add-on, name the language-specific failure that the task prompt cannot cover and confirm the merged count with `--stack`.

For script changes, keep local execution dependency-free and offline. Preserve the inspect-first local path, explicit backup warnings, scoped Cursor output, and refusal of unpinned remote mode on default `main`. Run `./scripts/check-rules.sh` and `bash -n scripts/sync-rules.sh`; the gate covers prompt-only merges, every prompt/stack/target combination, legacy stack-only output, Cursor frontmatter and scoping, unknown names, unsupported targets, backups, identical reruns, symlink refusal, and budget rejection.

## Reproducible evaluations

The harness in `evaluation/run.py` is intentionally small and boring. Each run gets a fresh temporary Git fixture, a fresh ephemeral agent session, the same task text across arms, and preserved raw final responses, event logs, diffs, test logs, and metrics. A result is evidence only with a named CLI/model configuration, repeatable commands, baselines, and enough context to see failures.

- Do not delete unfavorable runs, cherry-pick only passing trials, or describe a small pilot as universal proof.
- Keep tasks outcome-focused. Do not leak the repository prompt's wording into the task sent to every arm.
- Sanitize local usernames, home paths, credentials, and private data before committing new results.
- Keep the no-prompt and short generic-prompt baselines. A repository prompt should be compared with both.
- Model calls are not part of normal CI because they need credentials, network access, and cost. CI validates the harness syntax and committed packaging metrics; maintainers run evaluations explicitly and commit the raw output directory.

The token measurements use hash-locked dependencies and the named `o200k_base` encoding:

```bash
python3 -m pip install --require-hashes --no-deps -r requirements-tokenizer.txt
python3 evaluation/measure-tokens.py --output evaluation/context-metrics.json
python3 evaluation/measure-tokens.py --check evaluation/context-metrics.json
python3 evaluation/fingerprint.py --update evaluation/results/deepseek-flash-2026-12-28/summary.json
python3 evaluation/fingerprint.py --check evaluation/results/deepseek-flash-2026-12-28/summary.json
```

These counts describe that tokenizer at that version. They are not exact limits for Claude, Codex, Cursor, or every future tokenizer.

`measure-tokens.py` also enforces active-context ceilings for the always-on Cursor base, largest scoped task and stack, combined scoped maximum, and overloaded active maximum. Non-file-specific Cursor rules remain description-only Agent Requested rules without `globs`; code-aware rules can be adjusted with the documented common/all presets or `AWESOME_AGENT_RULES_CODE_GLOBS`.

## Pull request checklist

- [ ] `./scripts/check-rules.sh` passes.
- [ ] Every added or changed prompt is at most 34 lines and 275 words; every stack is at most 20 lines and 180 words.
- [ ] Markdown outputs stay at most 49 lines and 600 words; Cursor output stays within its per-file budgets.
- [ ] The prompt targets one recurring failure mode and every bullet addresses a concrete hallucination, bug, over-engineering pattern, weak test, or context-waste behavior.
- [ ] No generic style filler, duplicated base instruction, placeholder, secret, emoji, or agent-specific syntax appears in a prompt or stack.
- [ ] Prompt text is imperative, language-agnostic, and immediately copy-pasteable; stack-specific rules live under `stacks/`.
- [ ] Cursor task and stack rules remain conditionally scoped with relevant metadata; `base.mdc` remains the only always-on generated rule.
- [ ] The README prompt index, stack table, measured context summary, repository links, and roadmap are current.
- [ ] If prompts, base, stacks, or Cursor metadata changed, `evaluation/context-metrics.json` was regenerated and `measure-tokens.py --check` passes.
- [ ] Any new evaluation results include all planned arms and trials, raw outputs with local paths sanitized, and an honest discussion of negative or mixed findings.

## Pull requests and protected main

Changes land through pull requests. Use a conventional title such as `fix(cursor): stop broad rule attachment` or `docs: clarify token budgets`; the PR title workflow validates the prefix. Required checks are the rule gate, CodeQL analysis, dependency review, and PR title validation. Maintainers can run `./scripts/configure-github.sh --dry-run` to inspect repository automation settings and `--apply` with an authenticated `gh` admin session to enable PR-only protection, linear history, auto-merge, branch cleanup, vulnerability alerts, and automated security fixes.

Direct pushes, force pushes, and deletion of `main` are blocked once protection is applied. Dependabot opens grouped weekly pull requests for GitHub Actions and tokenizer dependencies.

By contributing, you agree that your contribution is licensed under the [MIT License](LICENSE).
