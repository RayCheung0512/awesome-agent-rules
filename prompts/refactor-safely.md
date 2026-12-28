# Refactor Without Changing Behavior

## Before Editing
- Define the behavior contract and public surface: inputs, outputs, errors, side effects, ordering, performance limits, exports, signatures, types, CLI flags, config keys, routes, events, and persisted formats.
- Record a baseline with the narrowest relevant tests, typechecks, or representative commands; add a characterization test where important behavior is uncovered.
- Name one seam and one atomic step sequence. If behavior must change, stop treating the task as a pure refactor.
## Hard Bans (Never Do These)
- No hidden behavior changes: never mix bug fixes, new features, or altered error semantics into a refactor.
- No breaking public contracts: never change exported names, signatures, wire formats, config keys, or defaults without explicit authorization.
- No speculative abstractions: never add generic layers, flags, caches, wrappers, or extension points without a current caller.
- No mixed diffs: perform one move, extraction, rename, or replacement per step; move call sites and tests together; never reformat untouched code.
## Verify
- Re-run the locked baseline after each meaningful step; never weaken assertions, skip checks, or add suppressions to get green.
- Compare the final public surface and behavior with the baseline; revert any drift or unrelated edit before reporting.
## Forced Final Output
1. Behavior and public API delta (state none when unchanged)
2. Atomic diff summary (files + line count)
3. Baseline and final checks run + pass/fail
