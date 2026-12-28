Updated [`parse_utc()`](<fixture>/app/timekit.py:5) to convert a trailing `Z` into `+00:00` before calling `datetime.fromisoformat()`. This works across all declared Python versions (`>=3.9`), including versions before native `Z` support was added.

Verified with the full test suite on Python 3.9.6, plus fractional-second `Z` timestamps and explicit-offset inputs. All checks pass.