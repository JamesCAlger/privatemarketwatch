"""Text slice R phase 2: turn the agent's PROPOSED rules of one run into three warehouse seeds.

The seeds hold proposals, not rules. Nothing downstream may publish from them; the dbt models that read them measure
them against checks (int_text_rate_proposed, int_text_check_*, int_text_proposal_verdict).

Usage: python proposals_to_seeds.py <run_dir> <seeds_dir> [--kind rate|name] [--fixture]
  --fixture  kind name only: load a FIXTURE run (folder named fixture*, notes starting FIXTURE:). Without it such a run is refused, so a hand-written
             fixture cannot be loaded as a real run. Kind name also reads <run_dir>/bundles/_manifest.tsv: every exported unit gets rows, a unit
             with no valid reply in either order gets answer `missing` in both.
  run_dir    a run folder of text_runs/ holding proposals/<unit_key>_{fwd,rev}.json (scripts/text/propose_rules.py)
  seeds_dir  where to write text_proposed_column.csv, text_proposed_shape_role.csv, text_proposed_code.csv (kind rate, the default) or
             text_name_proposed_rule.csv and text_name_proposed_case.csv (kind name, text slice L task L6: needs the warehouse venv
             for duckdb and the readings loader, which check that a proposed rule compiles and loads; a rule that does not gets
             loader_ok false and an empty pattern)

Kind rate: standard library only. Deterministic: rows sorted, LF line ends, no time stamp. run_id = the run folder's name.

text_proposed_column      one row per unit: column_holds in each order, same_in_both_orders.
text_proposed_shape_role  one row per (unit, shape, number_index): the role of the k-th number in each order. A shape
                          with no number in both orders gets one row with number_index 0 and empty roles. Two role lists
                          of different length make every row of the shape "not same". roles_fit_shape: both lists hold
                          exactly as many roles as the shape has '#'. A shape answered in one order only is "not same".
text_proposed_code        one row per (unit, code): the reference rate named in each order, rate_name_fwd/_rev (the name
                          normalised to the rate_name vocabulary of seed base_rate_series plus CDOR and BBSY, empty when
                          it maps to none; CDOR, CORRA, BBSY and BBSW stay four names),
                          rate_name (the agreed name when both orders give the same normalised name, else empty),
                          rate_name_note (CDOR and BBSY: the level check uses the CORRA and BBSW proxy series), basis in
                          each order, same_in_both_orders (normalised names compared; two unmapped names are compared as
                          upper-cased text, so "NIBOR" and "Norwegian Interbank Offered Rate" are the same).
"""
import csv
import json
import sys
from pathlib import Path

# Normalisation, first match wins (upper-cased text searched for each needle). CDOR, CORRA, BBSY and BBSW are four
# rates (fix round 1): the shared proxy series is a matter for the level check only. Order matters: CDOR and BBSY are
# tested before CORRA and BBSW ("Bank Bill Swap Bid" would otherwise match the BBSW needle "Bank Bill
# Swap"); Canadian prime is tested before PRIME (not the US prime rate: no series).
NAME_RULES = [
    (("CANADIAN PRIME", "CAD PRIME", "CAD BASE RATE", "CANADIAN BASE"), "", "Canadian prime: no series"),
    (("CDOR", "CANADIAN DOLLAR OFFERED"), "CDOR", "the level check uses the CORRA proxy series"),
    (("CORRA", "CANADIAN OVERNIGHT REPO"), "CORRA", ""),
    (("BBSY", "BANK BILL SWAP BID"), "BBSY", "the level check uses the BBSW proxy series"),
    (("BBSW", "BANK BILL SWAP"), "BBSW", ""),
    (("BKBM", "BANK BILL BENCHMARK", "NEW ZEALAND BANK BILL"), "BKBM", ""),
    (("SOFR", "SECURED OVERNIGHT FINANCING"), "SOFR", ""),
    (("SONIA", "STERLING OVERNIGHT"), "SONIA", ""),
    (("EURIBOR", "EURO INTERBANK"), "EURIBOR", ""),
    (("STIBOR", "STOCKHOLM INTERBANK"), "STIBOR", ""),
    (("SARON", "SWISS AVERAGE RATE OVERNIGHT"), "SARON", ""),
    (("NIBOR", "NORWEGIAN INTERBANK"), "NIBOR", ""),
    (("TONAR", "TONA", "TOKYO OVERNIGHT"), "TONA", ""),
    (("KORIBOR", "KOREA INTERBANK", "KOREAN INTERBANK"), "KORIBOR", ""),
    (("FEDERAL FUNDS", "FED FUNDS", "FEDFUNDS"), "FEDFUNDS", ""),
    (("LIBOR", "LONDON INTERBANK"), "LIBOR", ""),
    (("PRIME",), "PRIME", ""),
]


def norm_name(raw):
    s = (raw or "").strip().upper()
    if not s:
        return "", ""
    for needles, name, note in NAME_RULES:
        if any(n in s for n in needles):
            return name, note
    return "", ""


def compare_key(raw):
    """The key two answers are compared on: the matching rule (so "CAD Base Rate (Canadian prime)" and "Canadian
    base rate (CAD prime)" are one), else the upper-cased text."""
    s = (raw or "").strip().upper()
    for i, (needles, name, _note) in enumerate(NAME_RULES):
        if any(n in s for n in needles):
            return name or f"rule{i}"
    return s


def load(path):
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else None


def name_main(run_dir, seeds_dir):
    """Kind name (text slice L task L6): the proposed label_split rules of one run into seeds text_name_proposed_rule and
    text_name_proposed_case. Before a rule goes into a seed it is made to pass what the build would otherwise fail on: the pattern must
    compile in DuckDB (RE2) and the readings loader (readings_loader.wrappers._label_split) must accept it as a wrapper entry with its
    cases. A rule that does not gets loader_ok false, the loader's message, and an EMPTY pattern (so no check ever runs it). The dates the
    loader needs are placeholders: the dates of an accepted rule are the unit's (int_text_name_proposal_rule). Nothing is accepted here."""
    import duckdb

    here = Path(__file__).resolve().parent
    sys.path.insert(0, str(here.parent.parent))
    from readings_loader.wrappers import LoadError, flatten  # noqa: E402

    con = duckdb.connect(":memory:")
    run_id = run_dir.name
    # A fixture run (hand-written proposals on real unit keys) can never be loaded as a real run: the folder name starts with "fixture" and
    # --fixture is needed, or the notes start with FIXTURE: and the folder name does not. --fixture on a folder that is not named fixture* is refused too.
    flagged = [p.name for p in sorted((run_dir / "proposals").glob("*.json"))
               if str((load(p) or {}).get("note", "")).startswith("FIXTURE:")]
    is_fixture = run_id.startswith("fixture")
    if (is_fixture or flagged) and "--fixture" not in sys.argv:
        sys.exit(f"{run_id} is a fixture run (name or FIXTURE: notes): pass --fixture to load it, and never into warehouse/seeds")
    if "--fixture" in sys.argv and not is_fixture:
        sys.exit(f"--fixture needs a run folder whose name starts with 'fixture', not {run_id}")
    # Every exported unit gets rows, also one whose two replies were both invalid (no proposal file): the bundle manifest lists them.
    manifest = run_dir / "bundles" / "_manifest.tsv"
    exported = set()
    if manifest.exists():
        exported = {line.split("\t")[0] for line in manifest.read_text(encoding="utf-8").splitlines()[1:] if line.strip()}
    units = sorted(exported | {p.stem.rsplit("_", 1)[0] for p in (run_dir / "proposals").glob("*_*.json")
                               if p.stem.rsplit("_", 1)[1] in ("fwd", "rev")})
    rule_rows, case_rows = [], []
    for unit in units:
        for order in ("fwd", "rev"):
            p = load(run_dir / "proposals" / f"{unit}_{order}.json")
            if p is None:
                rule_rows.append([run_id, unit, order, "missing", "", "", "", "false", "no valid reply for this order", "", ""])
                continue
            answer = p.get("answer") or ""
            pattern = p.get("pattern") or ""
            parts, seps = list(p.get("parts") or []), list(p.get("separators") or [])
            ok, message = True, ""
            if answer == "rule":
                try:
                    con.execute("select regexp_full_match('x', ?)", [pattern])
                    cases = [{"label": c["label"], "parts": c["parts"]} for c in p.get("match_cases") or []]
                    entry = {"target": "label_split", "action": "label_split", "evidence": "proposed rule, checked for loading only",
                             "parameter": {"pattern": pattern, "parts": parts, "separators": seps, "format": "proposed_" + unit,
                                           "source_grade": "untested", "cases": cases},
                             "valid_from": "2000-01-01", "label_examples_match": [c["label"] for c in cases],
                             "label_examples_no_match": list(p.get("no_match_cases") or [])}
                    flatten("0000000000", {"reading_rules": [entry]})
                except (LoadError, duckdb.Error, KeyError, TypeError) as exc:
                    ok, message = False, (type(exc).__name__ + ": " + str(exc)).replace("\n", " ")[:300]
            rule_rows.append([run_id, unit, order, answer, pattern if ok else "", json.dumps(parts), json.dumps(seps, ensure_ascii=False),
                              str(ok).lower(), message, str(p.get("confidence", "")), (p.get("note") or "").replace("\n", " ")])
            for i, c in enumerate(p.get("match_cases") or [], 1):
                case_rows.append([run_id, unit, order, "match", f"{i:03d}", c.get("label", ""),
                                  json.dumps(c.get("parts") or {}, sort_keys=True, ensure_ascii=False)])
            for i, label in enumerate(p.get("no_match_cases") or [], 1):
                case_rows.append([run_id, unit, order, "no_match", f"{i:03d}", label, ""])
    write_seed("text_name_proposed_rule.csv",
          ["run_id", "unit_key", "run_order", "answer", "pattern", "parts_json", "separators_json", "loader_ok", "loader_message",
           "confidence", "note"], rule_rows, seeds_dir)
    write_seed("text_name_proposed_case.csv",
          ["run_id", "unit_key", "run_order", "case_kind", "case_index", "label", "parts_json"], case_rows, seeds_dir)


def write_seed(name, header, rows, seeds_dir):
    rows = sorted(rows, key=lambda r: [str(x) if not isinstance(x, int) else f"{x:06d}" for x in r])
    with open(seeds_dir / name, "w", newline="\n", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)
    print(f"{name}: {len(rows)} rows")


if "--kind" in sys.argv and sys.argv[sys.argv.index("--kind") + 1] == "name":
    name_main(Path(sys.argv[1]), Path(sys.argv[2]))
    sys.exit(0)

run_dir, seeds_dir = Path(sys.argv[1]), Path(sys.argv[2])
run_id = run_dir.name
units = sorted({p.stem.rsplit("_", 1)[0] for p in (run_dir / "proposals").glob("*_*.json")})
col_rows, shape_rows, code_rows = [], [], []
for unit in units:
    fwd = load(run_dir / "proposals" / f"{unit}_fwd.json") or {}
    rev = load(run_dir / "proposals" / f"{unit}_rev.json") or {}
    cf, cr = fwd.get("column_holds") or "", rev.get("column_holds") or ""
    col_rows.append([run_id, unit, cf, cr, str(bool(cf) and cf == cr).lower()])

    sf = {s["shape"]: list(s.get("roles") or []) for s in fwd.get("shapes") or []}
    sr = {s["shape"]: list(s.get("roles") or []) for s in rev.get("shapes") or []}
    for shape in sorted(set(sf) | set(sr)):
        a, b = sf.get(shape), sr.get(shape)
        n_hash = shape.count("#")
        both = a is not None and b is not None
        same_len = both and len(a) == len(b)
        fit = both and len(a) == n_hash and len(b) == n_hash
        width = max(len(a or []), len(b or []))
        if width == 0:
            shape_rows.append([run_id, unit, shape, 0, "", "", str(both).lower(), str(fit).lower()])
            continue
        for k in range(1, width + 1):
            ra = a[k - 1] if a is not None and k <= len(a) else ""
            rb = b[k - 1] if b is not None and k <= len(b) else ""
            same = same_len and ra == rb
            shape_rows.append([run_id, unit, shape, k, ra, rb, str(same).lower(), str(fit).lower()])

    cfm = {c["code"]: c for c in fwd.get("codes") or []}
    crm = {c["code"]: c for c in rev.get("codes") or []}
    for code in sorted(set(cfm) | set(crm)):
        a, b = cfm.get(code), crm.get(code)
        ra = (a or {}).get("reference_rate") or ""
        rb = (b or {}).get("reference_rate") or ""
        na, note_a = norm_name(ra)
        nb, note_b = norm_name(rb)
        same = a is not None and b is not None and compare_key(ra) == compare_key(rb)
        agreed = na if same else ""
        note = (note_a or note_b) if same else ""
        code_rows.append([run_id, unit, code, ra, rb, na, nb, agreed, note,
                          (a or {}).get("basis") or "", (b or {}).get("basis") or "", str(same).lower()])


def write(name, header, rows):
    rows = sorted(rows, key=lambda r: [str(x) if not isinstance(x, int) else f"{x:06d}" for x in r])
    with open(seeds_dir / name, "w", newline="\n", encoding="utf-8") as fh:
        w = csv.writer(fh, lineterminator="\n")
        w.writerow(header)
        w.writerows(rows)
    print(f"{name}: {len(rows)} rows")


write("text_proposed_column.csv",
      ["run_id", "unit_key", "column_holds_fwd", "column_holds_rev", "same_in_both_orders"], col_rows)
write("text_proposed_shape_role.csv",
      ["run_id", "unit_key", "shape", "number_index", "role_fwd", "role_rev", "same_in_both_orders",
       "roles_fit_shape"], shape_rows)
write("text_proposed_code.csv",
      ["run_id", "unit_key", "code", "reference_rate_fwd", "reference_rate_rev", "rate_name_fwd", "rate_name_rev",
       "rate_name", "rate_name_note", "basis_fwd", "basis_rev", "same_in_both_orders"], code_rows)
