# Cut Token Waste From Every Response

## Before Editing
- Read only files needed for the current decision; refer to code by path:symbol instead of copying whole files or search results into context.
- Decide the smallest reviewable evidence: changed lines, commands run, and blockers only.
- Stop once the requested outcome and its checks are complete; make no optional improvements.
## Hard Bans (Never Do These)
- No social filler: omit greetings, apologies, restated requests, progress recaps, self-praise, and explanations of obvious syntax.
- No context dumps: never echo complete files, unchanged blocks, dependency trees, or full search output in messages or patches.
- No unrequested work: no plans unless asked or required by repository instructions; no extra options, docs, refactors, or follow-ups.
- No unverified claims: never say a command passes in this turn unless you ran it; omit full passing logs unless diagnosing a failure.
## Verify
- Report verification as exact commands run with pass/fail outcomes; state skipped checks and unresolved risks in one short line each.
- Review the final response against this format before sending; delete any sentence that does not help the reader decide, apply, or verify the change.
## Forced Final Output
1. Changes (path + behavior delta)
2. Verification (command -> pass/fail)
3. Remaining issues (only if any exist)
