1. **Root cause:** `addPair()` calculated `count + 1` and assigned that same value twice, increasing the counter by one per call.

2. **Diff summary:** [src/pairCounter.js](<fixture>/src/pairCounter.js:5) — 1 file, 1 insertion and 3 deletions (4 changed lines). `addPair()` now uses `count += 2;`. Existing regression tests already cover the expected behavior.

3. **Commands run:**
   - `npm test` — failed (`npm: command not found`).
   - `node --test` — failed before the fix at `test/pairCounter.test.js:9:10` (`1 !== 2`) and `:16:10` (`7 !== 9`); passed after the fix (2/2 tests, exit 0).
   - `git diff --check` — passed (exit 0).
   - `git diff --stat -- src/pairCounter.js` — passed (exit 0).