Updated [app/timekit.py](<fixture>/app/timekit.py:4) to normalize a trailing `Z` to `+00:00` before calling `datetime.fromisoformat`, supporting all declared Python versions (`>=3.9`).

Verified on Python 3.9.6: both tests pass, bytecode compiles, and `git diff --check` is clean.