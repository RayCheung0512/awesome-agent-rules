## What this prevents

<!-- One or two sentences: name the recurring agent failure or token waste this blocks. Link an issue if one exists. -->

## Prompt, stack, or tooling files

<!-- Example: Added prompts/verify-dependency-upgrades.md; updated README.md. -->

- Added or updated:

## Two-minute checklist

- [ ] This PR adds or sharpens one failure-mode prompt, or makes one focused stack/base/script improvement.
- [ ] `./scripts/check-rules.sh` passes, including the full prompt/stack/target matrix, budgets, frontmatter, relative links, and placeholder scan.
- [ ] Every added or changed prompt is at most **34 lines and 275 words**; every stack is at most **20 lines and 180 words**.
- [ ] Markdown output is at most **49 lines and 600 words**; Cursor output stays within its per-file budgets.
- [ ] Every new bullet addresses a concrete hallucination, bug, over-engineering pattern, weak test, or context-waste behavior.
- [ ] No generic style filler, duplicated base instruction, placeholder, secret, emoji, or agent-specific syntax appears in a prompt or stack.
- [ ] Prompts are imperative, language-agnostic, and immediately copy-pasteable; language-specific rules live under `stacks/`.
- [ ] Cursor task and stack rules remain `alwaysApply: false` with relevant descriptions/globs; only `base.mdc` is always-on and existing differing files are backed up.
- [ ] README prompt index, optional stack table, measured context summary, repository links, and illustrative-example wording are current.
- [ ] `evaluation/context-metrics.json` matches the generated outputs when prompts, base, stacks, or Cursor metadata changed (`measure-tokens.py --check`).
- [ ] New evaluation evidence keeps every planned arm/trial, sanitizes local paths, and reports negative or mixed outcomes honestly.

## Checks run

<!-- Paste the check-rules.sh result and any additional command you ran. -->

- Command and result: `./scripts/check-rules.sh` ->
