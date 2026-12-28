Updated [`parse_utc()`](<fixture>/app/timekit.py:4) to convert a trailing `Z` to `+00:00` before calling `datetime.fromisoformat()`. This is compatible with every declared Python version (`>=3.9`), including 3.9 and 3.10.

Verified on Python 3.9.6: all unit tests pass, plus fractional-second `Z` timestamps parse with UTC offset zero.