Updated [`parse_utc`](<fixture>/app/timekit.py:4) to convert a trailing `Z` to `+00:00` before calling `datetime.fromisoformat`. This supports Python 3.9 and newer, while preserving explicit-offset behavior.

Verified on Python 3.9.6: both tests in `tests/test_timekit.py` pass.