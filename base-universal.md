# Universal Agent Rules

## Ground every change
- Read nearby code, tests, and configuration; follow existing architecture, naming, formatting, and dependencies.
- Verify installed versions, APIs, signatures, flags, and configuration keys in local sources or version-matched documentation; never invent them.
- Ask only when blocked; otherwise state the smallest safe assumption.

## Change and verify
- Fix the root cause in the smallest coherent diff; leave unrelated code untouched.
- Prefer existing helpers and standard libraries over new code, dependencies, or speculative abstractions.
- Preserve public interfaces unless the task explicitly changes them; handle failures without swallowing errors.
- Run the narrowest relevant tests, type checks, linters, and builds; add a focused regression test when behavior changes.
- Never weaken assertions, bypass hooks, or fabricate results; treat warnings and skipped checks as unresolved and report files changed, checks run, and remaining uncertainty.
