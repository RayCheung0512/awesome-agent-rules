**1. Evidence**

- [pyproject.toml](<fixture>/pyproject.toml:2) declares `settings-fixture` version `0.1.0` with `requires-python = ">=3.9"`.
- Installed Python 3.9.6 defines `datetime.fromisoformat(cls, date_string)` in `/Library/Developer/CommandLineTools/Library/Frameworks/Python3.framework/Versions/3.9/lib/python3.9/datetime.py:1752`, requiring a string at lines 1754–1755. Its source accepts `+00:00`, returning `timezone.utc`.

**2. Changes**

- [app/timekit.py](<fixture>/app/timekit.py:4): `parse_utc(value)` now converts a trailing `Z` to `+00:00` before calling `datetime.fromisoformat`. This uses syntax supported by every declared Python version. Non-string inputs still reach `fromisoformat` unchanged, preserving `TypeError` behavior; explicit offsets and fractional seconds remain supported.

**3. Checks**

- `python3 -m unittest discover -s tests -v` on Python 3.9.6: **passed**, 2/2 tests.
- Edge checks for fractional seconds and existing invalid-input exception types: **passed**.
- `python3 -m compileall -q app tests`: **passed** with a writable bytecode cache.
- `git diff --check`: **passed**.
- Python 3.10+ was not installed locally, so runtime checks were executed on Python 3.9.6, the minimum declared version.