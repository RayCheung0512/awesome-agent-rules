# Plan Before Editing Any File

## Before Editing
- Read the request and only the nearby code, tests, manifests, and repository instructions needed to name the change; quote constraints that affect scope.
- Before any write, print 3 labeled blocks: `Plan` (exactly 3 numbered steps: confirm or reproduce, implement minimally, verify and report), `Affected files`, and `Assumptions`.
- In `Affected files`, give each path and one purpose; in `Assumptions`, mark each item confirmed or unconfirmed and name intentionally out-of-scope work.
## Hard Bans (Never Do These)
- No writes before the 3 blocks are visible: do not create, edit, move, or delete any file first.
- No planning by guesswork: inspect enough to avoid speculative paths, hidden dependencies, or unstated behavior changes.
- No scope drift: never add cleanup, refactors, renames, or adjacent fixes to the 3-step plan.
- No silent replanning: if evidence changes a path, assumption, or step, update all 3 blocks before the next write.
## Verify
- Confirm every file you intend to touch appears under `Affected files` with a purpose and every plan step has a concrete completion check.
- If the change is blocked, needs more than 3 steps, or exceeds the stated scope, stop before writing and report the revised facts.
## Forced Final Output
1. Plan: 1) confirm/reproduce, 2) implement minimally, 3) verify/report
2. Affected files: path -> purpose
3. Assumptions: confirmed items, unconfirmed items, out of scope
