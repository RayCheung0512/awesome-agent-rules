# Fix Bugs With the Smallest Proven Diff

## Before Editing
- Quote the exact failing command, error line, and file:line. If you cannot reproduce it, stop and report what is missing.
- Read only the files on the stack trace / call path. Do not scan the whole repo.
- Write the root cause in 1 sentence before touching disk. No edits until you can name *why* the current code produces the exact observed error.
## Hard Bans (Never Do These)
- No speculative fixes: never guess a fix without confirming the failing state first.
- No silencing: never add `try/catch` swallowing, `as any`, `@ts-ignore`, `#[allow(...)]`, `.skip`, or weakened test assertions to turn red into green.
- No drive-by edits: do not reformat untouched lines, rename variables, or refactor adjacent code.
- Diff cap: if the fix needs >2 files or >30 changed lines, pause and ask before editing.
## Fix & Verify
- Patch only the root cause. Add 1 regression test that fails on the old code and passes on the new code.
- Re-run the exact failing command first, then the narrowest relevant test/typecheck/build. Never claim a command passed unless you ran it in this turn.
## Forced Final Output
1. Root cause (1 sentence)
2. Diff summary (files + line count)
3. Exact commands run + pass/fail result
