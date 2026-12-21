"""The clearing loop's thresholds (plan decision 21). The defaults are settings.json beside this file; the file is locked by gate F2,
so changing a value is a gate change and loosening one needs the owner.

    load()            the defaults
    load(path)        another file with exactly the same keys
"""
from __future__ import annotations

import json
from pathlib import Path

DEFAULTS = Path(__file__).resolve().parent / "settings.json"


def load(path=None) -> dict:
    """The settings at path (default settings.json). A missing key or an unknown key is a ValueError."""
    expected = set(json.loads(DEFAULTS.read_text(encoding="ascii")))
    data = json.loads(Path(path or DEFAULTS).read_text(encoding="ascii"))
    if not isinstance(data, dict):
        raise ValueError("settings: the file must hold one JSON object")
    missing = sorted(expected - set(data))
    unknown = sorted(set(data) - expected)
    if missing or unknown:
        raise ValueError("settings: missing keys %s, unknown keys %s" % (missing, unknown))
    return data
