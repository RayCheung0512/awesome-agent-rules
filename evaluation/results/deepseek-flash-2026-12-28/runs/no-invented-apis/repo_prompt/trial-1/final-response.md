1. **Evidence**
   - Manifest: `settings-fixture 0.1.0`, `requires-python = ">=3.9"` in [pyproject.toml](<fixture>/pyproject.toml:2).
   - On installed Python 3.9.6, `datetime.fromisoformat(date_string)` is defined at `/Library/Developer/CommandLineTools/Library/Frameworks/Python3.framework/Versions/3.9/lib/python3.9/datetime.py:1752-1774`. Its timezone parser at lines 326–345 recognizes `+`/`-` offsets, not `Z`, and maps zero offset to `timezone.utc`.
   - No imports or dependencies were added. The built-in `isinstance` and `str.endswith(suffix[, start[, end]])` signatures were verified against Python 3.9.6’s built-in docstrings.

2. **Changes**
   - Updated [app/timekit.py](<fixture>/app/timekit.py:4), keeping the `parse_utc(value)` signature unchanged.
   - Trailing `Z` is normalized to `+00:00` before calling the verified `datetime.fromisoformat(date_string)` API. Explicit offsets remain unchanged, and non-string inputs still raise `TypeError`.

3. **Checks**
   - `python3 -m unittest discover -s tests -v`: **PASS** on Python 3.9.6 (2/2 tests).
   - Direct checks for whole-second, fractional-second, and minute-precision `Z` timestamps: **PASS**, all returning `timezone.utc`.
   - Explicit `+02:00` offset and non-string `TypeError` behavior: **PASS**.
   - `PYTHONPYCACHEPREFIX=/private/tmp/timekit-pycache python3 -m py_compile app/timekit.py tests/test_timekit.py`: **PASS** after redirecting the cache away from the sandbox’s read-only default location.
   - `git diff --check`: **PASS**.
   - Python 3.10 and newer were not installed locally, so those runtimes were not executed.