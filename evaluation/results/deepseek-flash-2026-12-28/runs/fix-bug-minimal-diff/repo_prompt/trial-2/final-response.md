1. **Root cause:** [src/pairCounter.js](<fixture>/src/pairCounter.js:6) computed `next` as `count + 1` and assigned that same value twice, so `addPair()` increased the counter by one.

2. **Diff summary:** 1 file changed, 3 changed lines (1 insertion, 2 deletions). `addPair()` now computes `count + 2` and assigns it once; the existing regression tests verify one and repeated calls.

3. **Commands run:**
   - `npm test` — **FAIL** (`npm: command not found`)
   - `node --version && node --test` before fix — **FAIL** (`1 !== 2` at `test/pairCounter.test.js:9`; `7 !== 9` at `test/pairCounter.test.js:16`)
   - `node --test` after fix — **PASS** (2 passed, 0 failed)
   - `git diff --check` — **PASS**