"""Hash every file from outside warehouse/ that a build reads, at the start of a batch, and check it at the end (spec
section 10). The list comes from target/manifest.json, so it is what the last build read. data/filed is counted as outside:
in a worktree it is a link to another checkout.

Also pinned: every path in data/readings/_manifest.json "inputs" that lies outside warehouse/ (what the loader read), when
no pattern above covers it; record says which. A pattern or loader input that matches no file is an error (a broken
data/filed link must not give a short list), and so is an enabled model or test with no compiled code (run
.\\dbt.ps1 compile first). Seeds have no compiled code and are left out of that check, as are disabled nodes.

Run from warehouse/: .venv\\Scripts\\python.exe scripts\\input_pins.py record|check <file.json>
"""
import hashlib
import json
import re
import sys
from pathlib import Path

WAREHOUSE = Path(__file__).resolve().parents[1]
READINGS_MANIFEST = Path("data") / "readings" / "_manifest.json"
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


class PinError(Exception):
    pass


def without_code(manifest):
    """Enabled models and tests of the manifest with no compiled code (seeds never have any)."""
    return sorted(uid for uid, n in manifest["nodes"].items()
                  if n.get("resource_type") in ("model", "test") and (n.get("config") or {}).get("enabled", True)
                  and not n.get("compiled_code"))


def loader_inputs(readings_manifest):
    """The loader's inputs that lie outside warehouse/ (keys are relative to the repository root), as ../ paths."""
    return sorted("../" + k for k in readings_manifest.get("inputs", {}) if not k.startswith("warehouse/"))


def collect(patterns, readings_manifest, warehouse):
    """(pins, files per pattern, loader inputs no pattern covered). PinError when a pattern or input matches no file."""
    counts, out = {}, {}
    for pattern in patterns:
        found = pins([pattern], warehouse)
        counts[pattern] = len(found)
        out.update(found)
    empty = [p for p, n in counts.items() if n == 0]
    added = []
    for path in loader_inputs(readings_manifest):
        if path not in out:
            found = pins([path], warehouse)
            if not found:
                empty.append(path)
            out.update(found)
            added.append(path)
    if empty:
        raise PinError("matches no file: " + ", ".join(empty))
    return out, counts, added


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
    if command not in ("record", "check"):
        raise SystemExit("record or check")
    manifest = json.loads((WAREHOUSE / "target" / "manifest.json").read_text(encoding="utf-8"))
    missing = without_code(manifest)
    if missing:
        print(f"{len(missing)} enabled models or tests have no compiled code (first: {missing[0]}): run .\\dbt.ps1 compile first")
        return 2
    readings = json.loads((WAREHOUSE / READINGS_MANIFEST).read_text(encoding="utf-8"))
    try:
        now, counts, added = collect(globs(manifest), readings, WAREHOUSE)
    except PinError as error:
        print("input_pins: pattern " + str(error))
        return 2
    if command == "record":
        for pattern, n in counts.items():
            print(f"{n:6d}  {pattern}")
        for path in added:
            print(f"added from the loader manifest (no pattern covered it): {path}")
        Path(target).write_text(json.dumps(now, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        print(f"recorded {len(now)} files")
        return 0
    lines = difference(json.loads(Path(target).read_text(encoding="utf-8")), now)
    print("\n".join(lines) or "no input changed")
    return 1 if lines else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
