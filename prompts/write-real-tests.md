# Write Tests That Can Actually Fail

## Before Editing
- Name one behavior, input, and observable outcome; read existing tests, fixtures, and test conventions before choosing a level.
- Trace the real production path and identify only external, slow, or nondeterministic boundaries that may be mocked.
- For a bug fix, reproduce the failure first and capture the exact assertion or error the new test must produce on old code.
## Hard Bans (Never Do These)
- No mocking the function under test, its direct collaborators in the same module, or the value later asserted.
- No tautologies: never copy implementation math into the oracle, expect a value to equal itself, or assert only truthiness when shape matters.
- No green-washing: never use `.skip`, `.only`, loose snapshots, weakened assertions, arbitrary sleeps, or retries to hide a failure.
- No happy-path-only tests and no mock-call-only checks; assert concrete values, errors, state, or side effects.
## Verify
- Cover the happy path plus relevant empty, boundary, invalid, duplicate, timeout, permission, or partial-failure cases and assert failure-path state explicitly.
- Run the new test alone and with the relevant suite. Confirm it fails for the intended reason on old behavior and passes after the change; never claim an unrun command passed.
## Forced Final Output
1. Risk covered (behavior + cases)
2. Tests added or changed (file:line)
3. Commands run + pass/fail, including old-code failure confirmation
