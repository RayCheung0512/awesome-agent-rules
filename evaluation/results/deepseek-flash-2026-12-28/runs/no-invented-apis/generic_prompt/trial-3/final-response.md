Updated [`parse_utc`](<<fixture>/app/timekit.py:4>) to replace a trailing `Z` with `+00:00` before calling `datetime.fromisoformat`, making it compatible with Python 3.9+.

Verified all tests pass on Python 3.9.6, including `Z` timestamps with and without fractional seconds.