import unittest
from datetime import datetime, timedelta, timezone

from app.timekit import parse_utc


class TimekitTests(unittest.TestCase):
    def test_parses_z_suffix_as_utc(self):
        parsed = parse_utc("2026-01-15T12:00:00Z")
        self.assertEqual(parsed, datetime(2026, 1, 15, 12, 0, tzinfo=timezone.utc))
        self.assertEqual(parsed.utcoffset(), timedelta(0))

    def test_keeps_explicit_offset_behavior(self):
        parsed = parse_utc("2026-01-15T12:00:00+02:00")
        self.assertEqual(parsed, datetime(2026, 1, 15, 10, 0, tzinfo=timezone.utc))


if __name__ == "__main__":
    unittest.main()
