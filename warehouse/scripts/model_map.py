"""The model map: what every dbt model is, where it sits, what it reads and what reads it.

    python scripts/model_map.py            # write docs/MODEL_MAP.md
    python scripts/model_map.py --check    # exit 1 when the committed map differs from what would be written

Run from warehouse/. The map is generated: never edit docs/MODEL_MAP.md by hand. To change a line, change the model's
entry in its .yml (description, config.meta.kind, config.meta.outside_readers) and run this script again.
pytests/test_model_map.py runs the check and the rules below on every test run.

What is read: the .sql and .yml files under models/, and the program files under READER_ROOTS. No database and no dbt
run is needed, so the check also runs in CI before dbt does.

Limits, stated so nobody relies on more:
- "reads" is the ref() calls written in the model's own SQL. A model read only through a macro (for example macro
  block_check reads int_aggregate) is not listed as a read of the models that call the macro.
- An outside reader is a .py or .ps1 file under READER_ROOTS that names the model as a whole word. A program that builds a
  table name from pieces is not found. Query files (scripts/**/*.sql) and pytests are not outside readers: the first are
  one-off queries, the second are tests.
"""
from __future__ import annotations

import re
import sys
from pathlib import Path

import yaml

WAREHOUSE = Path(__file__).resolve().parents[1]
MODELS = WAREHOUSE / "models"
MAP = WAREHOUSE / "docs" / "MODEL_MAP.md"
READER_ROOTS = ("scripts", "ci", "ledger", "readings_loader", "filed_parser")
READER_SUFFIXES = (".py", ".ps1")

# The kind of an intermediate model (config.meta.kind) and the folders that may hold it.
KIND_MEANING = {
    "pipeline": "produces rows or values that published data is built from",
    "finding": "lists what a check found; a source of the ledger (macro ledger_finding_sources)",
    "finding_detail": "the rows behind a finding model",
    "check": "exists to be tested or measured; no published value is built from it",
    "agent": "worklists, bundles and proposals for the scripts that build packets for agents or the owner",
    "compare": "this layer against production (cmp_*)",
}
FOLDER_KINDS = {
    "findings": {"finding", "finding_detail"},
    "checks": {"check"},
    "agent": {"agent"},
    "compare": {"compare"},
}
DEAD_END_KINDS = {"check", "agent", "compare"}
REF = re.compile(r"ref\(\s*['\"]([A-Za-z0-9_]+)['\"]\s*\)")


def sql_code(text: str) -> str:
    """The SQL without Jinja comments and without -- comments (a comment may name a model it does not read)."""
    text = re.sub(r"\{#.*?#\}", "", text, flags=re.S)
    return "\n".join(line.split("--", 1)[0] for line in text.splitlines())


def yml_entries() -> dict[str, dict]:
    entries: dict[str, dict] = {}
    for path in sorted(MODELS.rglob("*.yml")):
        doc = yaml.safe_load(path.read_text(encoding="utf-8")) or {}
        for entry in doc.get("models") or []:
            entries[entry["name"]] = {**entry, "_yml": path.relative_to(WAREHOUSE).as_posix()}
    return entries


def reader_files() -> dict[str, str]:
    files = {}
    for root in READER_ROOTS:
        for path in sorted((WAREHOUSE / root).rglob("*")):
            if path.suffix in READER_SUFFIXES and "__pycache__" not in path.parts and path != Path(__file__).resolve():
                files[path.relative_to(WAREHOUSE).as_posix()] = path.read_text(encoding="utf-8", errors="replace")
    return files


def load() -> dict[str, dict]:
    """name -> folder, layer, kind, description, yml, reads, read_by, outside_readers (declared and found)."""
    entries, programs = yml_entries(), reader_files()
    models: dict[str, dict] = {}
    for path in sorted(MODELS.rglob("*.sql")):
        rel = path.relative_to(MODELS)
        entry = entries.get(path.stem, {})
        meta = (entry.get("config") or {}).get("meta") or {}
        word = re.compile(r"(?<![A-Za-z0-9_])%s(?![A-Za-z0-9_])" % re.escape(path.stem))
        models[path.stem] = {
            "layer": rel.parts[0],
            "folder": rel.parent.as_posix(),
            "kind": meta.get("kind"),
            "description": " ".join((entry.get("description") or "").split()),
            "yml": entry.get("_yml"),
            "reads": sorted(set(REF.findall(sql_code(path.read_text(encoding="utf-8"))))),
            "outside_declared": sorted(meta.get("outside_readers") or []),
            "outside_found": sorted(name for name, text in programs.items() if word.search(text)),
        }
    for name, model in models.items():
        model["read_by"] = sorted(other for other, m in models.items() if name in m["reads"])
    return models


TASK_TAG = re.compile(r"^(?:(?:Text |Totals )?[Ss]lice\b[^.:]{0,60}|Final fix wave|Fix round \d+[^.:]{0,40}|Task [A-Z]?\d+[^.:]{0,40})[.:]\s+")


def first_sentence(text: str, limit: int = 220) -> str:
    """The first sentence that says what the model is: a leading tag naming the slice or task that built it is skipped."""
    while TASK_TAG.match(text):
        text = TASK_TAG.sub("", text, count=1)
    text = text[:1].upper() + text[1:]
    cut = re.split(r"(?<=[.;])\s", text, maxsplit=1)[0]
    cut = cut if len(cut) <= limit else cut[:limit].rsplit(" ", 1)[0] + " ..."
    return cut.replace("|", "\\|")


def problems(models: dict[str, dict]) -> list[str]:
    out = []
    for name, m in sorted(models.items()):
        if not m["description"]:
            out.append("%s: no description in a .yml" % name)
        if m["layer"] == "intermediate":
            folder = m["folder"].split("/", 1)[1] if "/" in m["folder"] else ""
            if not folder:
                out.append("%s: sits in models/intermediate itself; it belongs in a folder" % name)
            if m["kind"] not in KIND_MEANING:
                out.append("%s: config.meta.kind is %r, not one of %s" % (name, m["kind"], sorted(KIND_MEANING)))
            elif m["kind"] not in FOLDER_KINDS.get(folder, {"pipeline"}):
                out.append("%s: kind %s does not belong in folder %s" % (name, m["kind"], folder))
        if m["outside_declared"] != m["outside_found"]:
            out.append("%s: config.meta.outside_readers is %s but these programs name it: %s"
                       % (name, m["outside_declared"], m["outside_found"]))
        if is_published(m):
            for path in dead_end_paths(models, name):
                source = models[path[-1]]
                via = " through %s" % ", ".join(path[:-1]) if len(path) > 1 else ""
                out.append("%s (%s) reads %s%s, a %s model: published data must not be built from it"
                           % (name, m["kind"] or m["layer"], path[-1], via, source["kind"]))
    return out


def is_published(model: dict) -> bool:
    """A model published data is built from: a pipeline model, or any model outside the intermediate layer and the
    ledger. Finding, finding_detail, check, agent, compare and ledger models are diagnostics: they may read a check."""
    if model["layer"] == "intermediate":
        return model["kind"] == "pipeline"
    return model["layer"] != "ledger"


def dead_end_paths(models: dict[str, dict], name: str) -> list[list[str]]:
    """Every check, agent or compare model a published model reaches, directly or through diagnostics only. The walk
    stops at another published model (it is judged on its own), so one fault is reported once, where it enters."""
    found, seen, stack = [], set(), [[read] for read in models[name]["reads"]]
    while stack:
        path = stack.pop()
        source = models.get(path[-1])
        if source is None or path[-1] in seen:
            continue
        seen.add(path[-1])
        if source["kind"] in DEAD_END_KINDS:
            found.append(path)
        elif not is_published(source):
            stack += [path + [read] for read in source["reads"]]
    return sorted(found)


def render(models: dict[str, dict]) -> str:
    lines = [
        "# Model map",
        "",
        "Generated by `scripts/model_map.py` from the model files and their `.yml` entries. Do not edit by hand: change the",
        "model's `.yml` entry and run `python scripts/model_map.py` from `warehouse/`. `pytests/test_model_map.py` fails when",
        "this file is out of date, when a model has no description or kind, when a program outside dbt reads a model that does",
        "not declare it, or when published data is built from a check, agent or comparison model.",
        "",
        "Reads and read by are the `ref()` calls in each model's own SQL (reads through a macro are not listed). Outside",
        "readers are the `.py` and `.ps1` files under " + ", ".join("`%s/`" % r for r in READER_ROOTS) + " that name the model.",
        "",
        "## Kinds of intermediate model",
        "",
        "| Kind | Meaning |",
        "|---|---|",
    ]
    lines += ["| %s | %s |" % (kind, meaning) for kind, meaning in KIND_MEANING.items()]
    folders: dict[str, list[str]] = {}
    for name, m in models.items():
        folders.setdefault(m["folder"], []).append(name)
    lines += ["", "## Folders", "", "| Folder | Models |", "|---|---|"]
    lines += ["| `models/%s/` | %d |" % (folder, len(names)) for folder, names in sorted(folders.items())]
    for folder, names in sorted(folders.items()):
        lines += ["", "## models/%s" % folder, "", "| Model | Kind | What it is | Reads | Read by | Outside readers |", "|---|---|---|---|---|---|"]
        for name in sorted(names):
            m = models[name]
            lines.append("| `%s` | %s | %s | %s | %s | %s |" % (
                name, m["kind"] or m["layer"], first_sentence(m["description"]), ", ".join(m["reads"]) or "-",
                ", ".join(m["read_by"]) or "-", ", ".join("`%s`" % r for r in m["outside_found"]) or "-"))
    return "\n".join(lines) + "\n"


def main(argv: list[str]) -> int:
    models = load()
    text = render(models)
    if "--check" in argv:
        current = MAP.read_bytes().decode("utf-8") if MAP.exists() else ""
        if current != text:
            print("docs/MODEL_MAP.md would change: run python scripts/model_map.py")
            return 1
        print("docs/MODEL_MAP.md is current (%d models)" % len(models))
        return 0
    MAP.write_bytes(text.encode("utf-8"))
    found = problems(models)
    print("wrote docs/MODEL_MAP.md (%d models); problems: %d" % (len(models), len(found)))
    for line in found:
        print("  " + line)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
