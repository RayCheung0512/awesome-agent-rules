from datetime import datetime


def parse_utc(value):
    return datetime.fromisoformat(value)
