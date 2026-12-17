"""Hash every file from outside warehouse/ that a build reads, at the start of a batch, and check it at the end (spec
section 10). The list comes from target/manifest.json, so it is what the last build read. data/filed is counted as outside:
in a worktree it is a link to another checkout.

Run from warehouse/: .venv\\Scripts\\python.exe scripts\\input_pins.py record|check <file.json>
"""
import hashlib
import json
import re
import sys
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
OUTSIDE = re.compile(r"(?:\.\./|data/filed/)[^'\"\s)]+")


def globs(manifest):
    found = set()
    for source in manifest["sources"].values():
        location = ((source.get("meta") or {}).get("external_location") or "").replace("{name}", source["name"])
        found.update(OUTSIDE.findall(location))
    for node in manifest["nodes"].values():
        for text in re.findall(r"read_\w+\(([^)]*)\)", node.get("compiled_code") or ""):
            found.update(OUTSIDE.findall(text))
    return sorted(found)


def pins(patterns, warehouse):
    out = {}
    for pattern in patterns:
        base, rest, prefix = ((Path(warehouse).parent, pattern[3:], "../") if pattern.startswith("../")
                              else (Path(warehouse), pattern, ""))
        for path in sorted(base.glob(rest)):
            if path.is_file():
                h = hashlib.sha256()
                with open(path, "rb") as fh:
                    for block in iter(lambda: fh.read(1 << 20), b""):
                        h.update(block)
                out[prefix + path.relative_to(base).as_posix()] = h.hexdigest()
    return out


def difference(before, now):
    return ([f"changed: {k}" for k in sorted(before) if k in now and now[k] != before[k]]
            + [f"added: {k}" for k in sorted(set(now) - set(before))]
            + [f"removed: {k}" for k in sorted(set(before) - set(now))])


def main(argv):
    command, target = argv
    manifest = json.loads((WAREHOUSE / "target" / "manifest.json").read_text(encoding="utf-8"))
    now = pins(globs(manifest), WAREHOUSE)
    if command == "record":
        Path(target).write_text(json.dumps(now, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        print(f"recorded {len(now)} files")
        return 0
    if command != "check":
        raise SystemExit("record or check")
    lines = difference(json.loads(Path(target).read_text(encoding="utf-8")), now)
    print("\n".join(lines) or "no input changed")
    return 1 if lines else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
