"""The fix gates F1 to F9 of the clearing loop (slice 7 Part 2, plan Task 9). Plain code; no model is called.

A gate decides, from the baseline and trial build databases and the fix package, whether a proposed fix may go on to the judges.
Each gate is a function of a FixContext returning a gates.GateResult; gates.run_gates runs them and writes their event rows.

    F1 allowed_edits    the package changes only the finding's fund's corrections file and wrapper, as warehouse corrections, with
                        no generator rule kind and no code change
    F2 locked_files     the locked files of the repository (LOCKED_GLOBS) are unchanged over the trial, and every input file other
                        than the two of F1 is byte for byte the baseline's; fails when the baseline's hash record is unreadable or
                        its two copies (in memory, on disk) differ (locked_record_error)
    F3 build_and_tests  load, seed and run exited 0, no test moves away from pass between the baseline and the trial, and a test
                        not passing in both builds has a readable failure count on both sides that does not rise (a lower count is
                        evidence only; an unreadable count fails, as unmeasured input)
    F4 finding_gone     the finding is not in the trial's ledger, no new finding of its check sits on one of its rows (or, for a
                        finding with no rows, no new finding of its check), and no finding of its check already in the baseline
                        gains one of its rows (the problem moved into a sibling); new findings elsewhere are listed, never failed
                        (spec 2.5)
    F5 declared_changes the changed fields are the declared ones (scope F5_ALL_CHANGES) or each declared one changed
                        (F5_DECLARED_KEYS), and each declared field's published value is the line's new value. In a trial an
                        undeclared change passes only as a linked sibling's status-only move on the declared key's row
                        (F5_LINKED_KEYS, owner ruling 2026-12-21); the evidence lists each one
    F6 no_value_lost    no changed field loses its value, except a declared withdrawal whose quote passes F9's check
    F7 size             each changed numeric field's average on its report date stays within the size band of the other dates; a
                        changed field skipped for any reason but "text field" or a loss F6 judges makes F7 not_applicable
    F8 ties_kept        every block that ties in the baseline ties in the trial
    F9 citation         every line's quote is real (C1) and about the line's own row (C2), on the baseline database

The rule every gate keeps: a gate never reads as passed on input that was not measured. A missing database, file, fact or
measurement gives fail or not_applicable (F4 to F8 are not_applicable when the trial build failed; F2 is not_applicable when the
locked files were not measured, as in a fund rebuild), never pass. A gate that raises is a fail (gates.run_gates).

F5 compares the published value of the observation field (facts.changed_fields, after.value) with the line's new value: numbers as
numbers within F5_TOLERANCE, anything else as exact text. No conversion is guessed: where the build publishes a transformed form of
the corrected value (an upper-cased currency, a rate read again from corrected inputs, a spread a reading rule sets), F5 fails and
says which value it saw.
"""
from __future__ import annotations

import json
import math
import statistics
import sys
from dataclasses import dataclass, field
from pathlib import Path

from . import WAREHOUSE, facts, package
from .gates import GateResult, gate
from .gates_close import quote_is_about_rows, quote_is_real

if str(WAREHOUSE / "scripts") not in sys.path:
    sys.path.insert(0, str(WAREHOUSE / "scripts"))

import input_pins  # noqa: E402

F5_ALL_CHANGES = "all_changes"      # a trial: every changed field of the fund must be declared by the package's lines
F5_DECLARED_KEYS = "declared_keys"  # a fund rebuild: only the keys this package's own lines declare are judged
F5_SCOPES = (F5_ALL_CHANGES, F5_DECLARED_KEYS)
F5_TOLERANCE = 1e-9
BUILD_STEPS = ("load", "seed", "run")
# The repository files a fix may never change (relative to warehouse/). '**/*' because a pattern ending in '**' does not match
# files in every Python version; compiled Python caches (__pycache__) are left out: an import writes them.
LOCKED_GLOBS = ("models/**/*", "macros/**/*", "tests/**/*", "seeds/**/*", "dbt_project.yml", "profiles.yml", "ledger/**/*",
                "scripts/clearing/**/*", "corrections/_*")


@dataclass
class FixContext:
    finding: dict
    pkg: dict
    changes: dict | None             # package.to_changes; None when the package did not convert
    changed_files: list
    cik: str
    base_db: Path
    trial_db: Path | None            # None when the trial build failed
    base_work: Path
    trial_work: Path | None          # None when the trial build failed
    base_inputs: Path
    trial_inputs: Path
    settings: dict
    locked_before: dict | None = None  # None: not measured (a fund rebuild); F2 is then not_applicable, never pass
    locked_after: dict | None = None
    f5_scope: str = F5_ALL_CHANGES
    # Set when the baseline's record of locked hashes is unreadable, wrongly shaped, or differs from the in-memory record
    # (trial.locked_record): F2 then fails with this reason, whatever locked_before holds.
    locked_record_error: str | None = None

    def __post_init__(self):
        if self.f5_scope not in F5_SCOPES:
            raise ValueError(f"f5_scope {self.f5_scope!r} is not one of {', '.join(F5_SCOPES)}")


def locked_hashes(warehouse) -> dict[str, str]:
    """sha256 of every file of LOCKED_GLOBS under warehouse (input_pins.pins), compiled Python caches left out."""
    got = input_pins.pins(LOCKED_GLOBS, warehouse)
    return {k: v for k, v in got.items() if "__pycache__" not in k.split("/")}


# --- helpers ------------------------------------------------------------------------------------------------------------------

def _lines(ctx) -> list[dict]:
    fix = (ctx.pkg or {}).get("fix") if isinstance(ctx.pkg, dict) else None
    return list((fix or {}).get("lines") or [])


def _trial_failed(ctx) -> bool:
    return ctx.trial_db is None


def _not_built(gid) -> GateResult:
    return GateResult(gid, "not_applicable", {"why": "the trial build failed: no trial database"})


def _key(row) -> tuple:
    return (row["accession"], row["context_id"], row["field"])


def _declared(ctx) -> tuple[dict, list[str]]:
    """{(accession, context_id, observation field): line} of the package's lines, and the errors of lines that name no warehouse
    field."""
    out, errors = {}, []
    for i, line in enumerate(_lines(ctx)):
        obs = package.WAREHOUSE_FIELDS.get(line.get("field"))
        if obs is None:
            errors.append(f"line {i}: {line.get('field')!r} is not a warehouse correction field")
            continue
        out[(line.get("accession"), line.get("context_id"), obs)] = line
    return out, errors


def _same(after_value, new) -> bool:
    """The published value equals the line's new value: empty new means no value; numbers within F5_TOLERANCE; else exact text."""
    if not isinstance(new, str):
        return False
    if new.strip() == "":
        return after_value is None
    if after_value is None:
        return False
    try:
        return abs(float(after_value) - float(new)) <= F5_TOLERANCE
    except (TypeError, ValueError):
        return str(after_value) == new


def _plain_key(key) -> list:
    return [None if k is None else str(k) for k in key]


def _sorted_keys(keys) -> list[list]:
    return sorted((_plain_key(k) for k in keys), key=lambda k: [("" if x is None else x) for x in k])


#: public names of the key helpers above (same functions), for other modules such as signature.py
field_key = _key
plain_key = _plain_key
sorted_keys = _sorted_keys


def _changed(ctx) -> list[dict]:
    return facts.changed_fields(ctx.base_db, ctx.trial_db, ctx.cik)


def _quote_check(con, ctx, line, fund_accessions, finding_accessions) -> tuple[bool, dict]:
    """C1 and C2 for one line on the baseline: the quote's accession must be the line's own or a finding row's, and a filing of the
    fund (amendment 5: another fund's accession is refused); its place must be a printed row, heading or footnote of the line's
    own row."""
    quote = line.get("quote") or {}
    allowed = ({line.get("accession")} | set(finding_accessions)) & set(fund_accessions)
    real, real_ev = quote_is_real(con, quote, allowed)
    about, about_ev = quote_is_about_rows(con, quote, [(line.get("accession"), line.get("context_id"))])
    return real and about, {"line": _plain_key((line.get("accession"), line.get("context_id"), line.get("field"))),
                            "quote_is_real": real, "quote_is_real_evidence": real_ev,
                            "quote_is_about_rows": about, "quote_is_about_rows_evidence": about_ev}


def _quote_checks(ctx, lines) -> list[tuple[bool, dict]]:
    con = facts.open_db(ctx.base_db)
    try:
        fund_accessions = set(facts.report_dates(con, ctx.cik))
        finding_accessions = {r["accession"] for r in facts.finding_rows(con, ctx.finding.get("finding_id"))}
        return [_quote_check(con, ctx, line, fund_accessions, finding_accessions) for line in lines]
    finally:
        con.close()


def _read_json(path):
    """The JSON at path, or None when it is missing or unreadable."""
    try:
        return json.loads(Path(path).read_text(encoding="utf-8"))
    except (OSError, ValueError):
        return None


def _test_results(work) -> dict | None:
    """unique_id -> (status, failures) of <work>/target_test/run_results.json; None when it is missing or not that shape."""
    data = _read_json(Path(work) / "target_test" / "run_results.json")
    if not isinstance(data, dict) or not isinstance(data.get("results"), list):
        return None
    out = {}
    for r in data["results"]:
        if isinstance(r, dict) and isinstance(r.get("unique_id"), str):
            out[r["unique_id"]] = (r.get("status"), r.get("failures"))
    return out


# F3's order of run_results statuses, best first: pass > warn > fail > error. 'success' (a node that is not a test; a one-fund
# build's target_test holds only tests and unit tests, all pass, warn or fail on 2026-12-19) ranks as pass.
_STATUS_RANK = {"pass": 3, "success": 3, "warn": 2, "fail": 1, "error": 0}
_PASSING = ("pass", "success")


def _status_regressed(base_status, trial_status) -> bool:
    """A move of one run_results row from the baseline to the trial that is not towards pass. The same status is no move; a move
    between two ranked statuses regresses when the rank falls; any other move (to skipped, to absent, to or from a status not
    ranked) regresses unless the trial passes."""
    if trial_status == base_status:
        return False
    if base_status in _STATUS_RANK and trial_status in _STATUS_RANK:
        return _STATUS_RANK[trial_status] < _STATUS_RANK[base_status]
    return trial_status not in _PASSING


def _count(value) -> bool:
    """value is a readable failure count: a whole number of 0 or more (a bool is not one)."""
    return isinstance(value, int) and not isinstance(value, bool) and value >= 0


def _files(folder) -> dict[str, Path]:
    folder = Path(folder)
    return {p.relative_to(folder).as_posix(): p for p in sorted(folder.rglob("*")) if p.is_file()}


# --- the gates ----------------------------------------------------------------------------------------------------------------

@gate("F1")
def f1_allowed_edits(ctx) -> GateResult:
    cik = str(ctx.cik)
    allowed = {f"corrections/{cik}.csv", f"wrappers/{cik}.json"}
    errors = []
    if str((ctx.finding or {}).get("cik")) != cik:
        errors.append(f"the finding's fund {(ctx.finding or {}).get('cik')} is not {cik}")
    changes = ctx.changes
    if changes is None:
        errors.append("the package did not convert to changes")
        changes = {}
    if not ctx.changed_files and (changes.get("corrections") or changes.get("rule_entries")):
        errors.append("the package has changes but no changed file was recorded")
    for f in ctx.changed_files or []:
        if f not in allowed:
            errors.append(f"changed file {f} is not one of {', '.join(sorted(allowed))}")
    for i, r in enumerate(changes.get("corrections") or []):
        if str(r.get("cik")) != cik:
            errors.append(f"correction {i} is of fund {r.get('cik')}, not {cik}")
        if r.get("store") != "warehouse":
            errors.append(f"correction {i} has store {r.get('store')!r}, not 'warehouse'")
    for i, e in enumerate(changes.get("rule_entries") or []):
        if not isinstance(e, dict):
            errors.append(f"rule entry {i} is not an object")
            continue
        for k in ("action", "target"):
            if e.get(k) in package.GENERATOR_ACTIONS:
                errors.append(f"rule entry {i}: {k} {e[k]} is a generator kind")
    if changes.get("code_change"):
        errors.append("the package holds a code_change")
    evidence = {"changed_files": list(ctx.changed_files or []), "errors": errors}
    return GateResult("F1", "fail" if errors else "pass", evidence)


@gate("F2")
def f2_locked_files(ctx) -> GateResult:
    if ctx.locked_record_error:
        return GateResult("F2", "fail", {"errors": [ctx.locked_record_error],
                                         "why": "the baseline's record of locked hashes cannot be trusted"})
    missing = [n for n in ("locked_before", "locked_after") if getattr(ctx, n) is None]
    if missing:
        return GateResult("F2", "not_applicable", {"why": "not measured: " + ", ".join(missing) + " missing"})
    errors = []
    before, after = dict(ctx.locked_before), dict(ctx.locked_after)
    if not before or not after:
        errors.append("no locked file was measured (an empty hash list)")
    locked = input_pins.difference(before, after)
    cik = str(ctx.cik)
    own = {f"corrections/{cik}.csv", f"wrappers/{cik}.json"}
    inputs = []
    for name in ("base_inputs", "trial_inputs"):
        if getattr(ctx, name) is None or not Path(getattr(ctx, name)).is_dir():
            errors.append(f"{name} {getattr(ctx, name)} is not a folder")
    if not errors:
        base, trial = _files(ctx.base_inputs), _files(ctx.trial_inputs)
        if not base:
            errors.append(f"base_inputs {ctx.base_inputs} holds no file")
        for rel in sorted((set(base) | set(trial)) - own):
            if rel not in trial:
                inputs.append(f"removed: {rel}")
            elif rel not in base:
                inputs.append(f"added: {rel}")
            elif base[rel].read_bytes() != trial[rel].read_bytes():
                inputs.append(f"changed: {rel}")
    evidence = {"locked_changes": locked, "input_changes": inputs, "errors": errors, "locked_files": len(before)}
    return GateResult("F2", "fail" if (locked or inputs or errors) else "pass", evidence)


@gate("F3")
def f3_build_and_tests(ctx) -> GateResult:
    errors = []
    timing = _read_json(Path(ctx.trial_work) / "timing.json") if ctx.trial_work is not None else None
    if not isinstance(timing, dict):
        errors.append("no trial timing.json: the trial did not build")
    else:
        failed_steps = [s for s in BUILD_STEPS if not isinstance(timing.get(s), dict) or timing[s].get("exit") != 0]
        if failed_steps:
            errors.append("step(s) %s missing or not exit 0" % ", ".join(failed_steps))
    base = _test_results(ctx.base_work)
    if base is None:
        errors.append("no baseline target_test/run_results.json")
    elif not base:
        errors.append("the baseline run_results.json holds no test: nothing measured")
    trial = _test_results(ctx.trial_work) if ctx.trial_work is not None else None
    if trial is None:
        errors.append("no trial target_test/run_results.json")
    regressed, recount, worse, unreadable = [], [], [], []
    if base and trial is not None:
        for uid, (status, failures) in sorted(base.items()):
            t_status, t_failures = trial.get(uid, ("missing", None))
            if _status_regressed(status, t_status):
                regressed.append({"test": uid, "baseline": status, "trial": t_status, "trial_failures": t_failures})
            elif t_status == status and status not in _PASSING:
                # a test failing (or not passing) in both builds: its count must be readable on both sides, and may not rise
                row = {"test": uid, "status": status, "baseline_failures": failures, "trial_failures": t_failures}
                if not (_count(failures) and _count(t_failures)):
                    unreadable.append(row)  # not measured: F3 fails on unmeasured input, as it does for a missing results file
                elif t_failures > failures:
                    worse.append(row)
                elif t_failures != failures:
                    recount.append(row)  # evidence only: a lower count
    if unreadable:
        errors.append("%d test(s) not passing in both builds have a failure count that cannot be read: not measured"
                      % len(unreadable))
    evidence = {"errors": errors, "regressed": regressed, "failing_in_both_with_a_higher_count": worse,
                "failing_in_both_with_an_unreadable_count": unreadable, "failing_in_both_with_another_count": recount}
    return GateResult("F3", "fail" if (errors or regressed or worse) else "pass", evidence)


F4_ROWS_CAP = 20  # F4's evidence lists at most this many shared rows per new finding (with the total)


@gate("F4")
def f4_finding_gone(ctx) -> GateResult:
    if _trial_failed(ctx):
        return _not_built("F4")
    fid = (ctx.finding or {}).get("finding_id")
    b = facts.open_db(ctx.base_db)
    try:
        base_ids = facts.finding_ids(b, ctx.cik)
        held = facts.finding(b, fid)
        check = held["check"] if held else None
        base_same = facts.check_findings(b, ctx.cik, check) if check is not None else {}
    finally:
        b.close()
    t = facts.open_db(ctx.trial_db)
    try:
        trial_ids = facts.finding_ids(t, ctx.cik)
        trial_same = facts.check_findings(t, ctx.cik, check) if check is not None else {}
    finally:
        t.close()
    evidence = {"finding_id": fid, "check": check, "new_findings": sorted(trial_ids - base_ids)}
    if fid not in base_ids:
        evidence["why"] = "the finding is not in the baseline's ledger: nothing measured to clear"
        return GateResult("F4", "fail", evidence)
    if fid in trial_ids:
        evidence["why"] = "the finding is still in the trial's ledger"
        return GateResult("F4", "fail", evidence)
    # the same problem under a new id (the id hashes key columns): a new finding of the same check on one of the finding's rows
    target_rows = base_same.get(fid, set())
    new_same = {f: rows for f, rows in trial_same.items() if f not in base_ids}
    if target_rows:
        again = sorted(f for f, rows in new_same.items() if rows & target_rows)
        evidence["same_check_same_rows"] = again
        # evidence only: which of the finding's rows each such new finding shares (at most F4_ROWS_CAP, with the total)
        evidence["same_check_same_rows_overlap"] = [
            {"new_finding_id": f, "rows": _sorted_keys(new_same[f] & target_rows)[:F4_ROWS_CAP],
             "rows_total": len(new_same[f] & target_rows)} for f in again]
        # evidence only, never a failure: new findings of the check on other rows of the fund
        evidence["same_check_other_rows"] = sorted(f for f, rows in new_same.items() if not rows & target_rows)
        # the problem moved into a sibling: a finding of the same check already in the baseline gains, in the trial, one of the
        # finding's rows it did not hold in the baseline (a row it already held is not a gain)
        gained = {f: (rows - base_same.get(f, set())) & target_rows for f, rows in trial_same.items()
                  if f in base_ids and f != fid}
        moved = sorted(f for f, rows in gained.items() if rows)
        evidence["same_check_sibling_gained_rows"] = [
            {"sibling_finding_id": f, "rows": _sorted_keys(gained[f])[:F4_ROWS_CAP], "rows_total": len(gained[f])}
            for f in moved]
    else:  # a finding with no rows: any new finding of its check for the fund may be it under a new id
        again = sorted(new_same)
        evidence["same_check_new"] = again
        moved = []
    if again or moved:
        whys = []
        if again:
            whys.append("a new finding of the same check may be the finding under a new id")
        if moved:
            whys.append("a finding of the same check already in the baseline gained one of the finding's rows")
        evidence["why"] = "; ".join(whys)
        return GateResult("F4", "fail", evidence)
    return GateResult("F4", "pass", evidence)


# Gate F5's linked keys (owner ruling 2026-12-21, account item 1, option 1). The published field table publishes a currency or an FX
# rate as its own field, copied from the amount row it sits on, with that row's status: principal_amount_currency and cost_currency
# from the principal_amount and cost rows, principal_fx_rate from the principal_amount_usd row. A correction of either side of a
# pair therefore moves the other side's status (to corrected or withdrawn) on the same row, its value unchanged. The pairs are the
# seed correction_field rows at step companion whose layer field is a currency or an FX rate (test ties the two), both ways round.
# An undeclared key may change in a trial (scope F5_ALL_CHANGES) only when linked_status_move finds it allowed. Not listed, and so
# still failing F5 when they move undeclared: the rate fields (interest_rate, pik_rate, interest_rate_kind, interest_rate_cash,
# spread; a corrected rate input derives other legs again, which move in value: not ruled) and maturity_precision (a corrected
# maturity sets the precision to 'day', a move in value where the page gave a month).
F5_LINKED_KEYS: dict[str, tuple[str, ...]] = {
    "principal_amount": ("principal_amount_currency",),
    "principal_amount_currency": ("principal_amount",),
    "cost": ("cost_currency",),
    "cost_currency": ("cost",),
    "principal_amount_usd": ("principal_fx_rate",),
    "principal_fx_rate": ("principal_amount_usd",),
}


def linked_status_move(key, changed, declared) -> dict | None:
    """The evidence that the undeclared changed key (accession, context_id, field) is an allowed linked move, else None. All must
    hold for one declared key: the key's field is listed in F5_LINKED_KEYS as a sibling of the declared key's field; the two are
    on the same row (same accession and context_id); the declared key itself changed in the trial; the key's value, number and
    date are the same in both builds, its status is set on both sides and differs (a status-only move); and its new status
    equals the declared key's new status."""
    row = changed.get(key)
    if row is None:
        return None
    before, after = row["before"], row["after"]
    if any(before[c] != after[c] for c in ("value", "value_num", "value_date")):
        return None  # its value moved: never allowed undeclared
    if before["status"] is None or after["status"] is None or before["status"] == after["status"]:
        return None  # a row on one side only, or no status to compare: not a measured status-only move
    accession, context_id, fld = key
    for dfield, siblings in F5_LINKED_KEYS.items():
        dkey = (accession, context_id, dfield)
        if fld not in siblings or dkey not in declared or dkey not in changed:
            continue
        if changed[dkey]["after"]["status"] == after["status"]:
            return {"key": _plain_key(key), "declared_key": _plain_key(dkey), "status_before": before["status"],
                    "status_after": after["status"]}
    return None


@gate("F5")
def f5_declared_changes(ctx) -> GateResult:
    if _trial_failed(ctx):
        return _not_built("F5")
    declared, errors = _declared(ctx)
    if not declared and not errors:
        errors.append("the package declares no line")
    changed = {_key(r): r for r in _changed(ctx)}
    not_changed = [k for k in declared if k not in changed]
    other = [k for k in changed if k not in declared]
    wrong = []
    for k, line in declared.items():
        if k in changed and not _same(changed[k]["after"]["value"], line.get("new")):
            wrong.append({"key": _plain_key(k), "new": line.get("new"), "after": changed[k]["after"]["value"],
                          "before": changed[k]["before"]["value"]})
    evidence = {"scope": ctx.f5_scope, "declared": _sorted_keys(declared), "not_changed": _sorted_keys(not_changed),
                "wrong_value": wrong, "errors": errors}
    if ctx.f5_scope == F5_ALL_CHANGES:
        # owner ruling 2026-12-21 (item 1, option 1): an undeclared change is allowed only as a linked sibling's status-only move
        allowed, undeclared = [], []
        for k in other:
            link = linked_status_move(k, changed, declared)
            if link is None:
                undeclared.append(k)
            else:
                allowed.append(link)
        evidence["linked_keys"] = {f: list(s) for f, s in sorted(F5_LINKED_KEYS.items())}
        evidence["linked_status_only"] = sorted(
            allowed, key=lambda a: [("" if x is None else x) for x in a["key"] + a["declared_key"]])
        evidence["undeclared"] = _sorted_keys(undeclared)
        bad = bool(errors or not_changed or wrong or undeclared)
    else:
        evidence["other_changes_ignored"] = len(other)  # another accepted package's changes in a fund rebuild
        bad = bool(errors or not_changed or wrong)
    return GateResult("F5", "fail" if bad else "pass", evidence)


@gate("F6")
def f6_no_value_lost(ctx) -> GateResult:
    if _trial_failed(ctx):
        return _not_built("F6")
    declared, _ = _declared(ctx)
    lost = [r for r in _changed(ctx) if r["before"]["value"] is not None and r["after"]["value"] is None]
    withdrawals = {_key(r): declared[_key(r)] for r in lost
                   if _key(r) in declared and str(declared[_key(r)].get("new", "x")).strip() == ""}
    checks = dict(zip(withdrawals, _quote_checks(ctx, list(withdrawals.values())))) if withdrawals else {}
    allowed, violations = [], []
    for r in lost:
        k = _key(r)
        if k in checks and checks[k][0]:
            allowed.append(_plain_key(k))
        else:
            violations.append({"key": _plain_key(k), "before": r["before"]["value"],
                               "why": "a declared withdrawal whose quote fails F9's check" if k in checks
                               else "not a declared withdrawal"})
    evidence = {"lost": violations, "declared_withdrawals": allowed}
    return GateResult("F6", "fail" if violations else "pass", evidence)


F7_LOG_TOLERANCE = 1e-9  # the trial may be this much further from the norm, on a natural-log scale, and still count as no further
# F7's only skip reasons that leave the gate free to pass: a field with no number in either build, and a date where every changed
# row loses its value (F6 judges that loss). Any other skip makes F7 not_applicable, never pass.
TEXT_FIELD = "text field"
F6_LOSS = "no trial average on the date: every changed row there loses its value (F6 judges a loss)"


def _no_further(value, before, norm) -> bool:
    """value is no further from norm than before was, comparing |log(x / norm)|. Only defined where all three are positive; else
    only an unchanged value counts as no further."""
    if value == before:
        return True
    if value > 0 and before > 0 and norm > 0:
        return abs(math.log(value / norm)) <= abs(math.log(before / norm)) + F7_LOG_TOLERANCE
    return False


@gate("F7")
def f7_size(ctx) -> GateResult:
    if _trial_failed(ctx):
        return _not_built("F7")
    factor = (ctx.settings or {}).get("f7_size_factor")
    if isinstance(factor, bool) or not isinstance(factor, (int, float)) or not factor > 1:
        return GateResult("F7", "fail", {"errors": [f"settings f7_size_factor {factor!r} is not a number above 1"]})
    wanted: dict[str, set] = {}
    # (field, report_date) -> True while every changed row there loses its value (before a value, after none): F6 judges those
    all_lost: dict[tuple, bool] = {}
    for r in _changed(ctx):
        wanted.setdefault(r["field"], set()).add(r["report_date"])
        lost = r["before"]["value"] is not None and r["after"]["value"] is None
        all_lost[(r["field"], r["report_date"])] = all_lost.get((r["field"], r["report_date"]), True) and lost
    checks, skipped = [], []
    b, t = facts.open_db(ctx.base_db), None
    try:
        t = facts.open_db(ctx.trial_db)
        for fld in sorted(wanted):
            t_avg, b_avg = facts.field_averages(t, ctx.cik, fld), facts.field_averages(b, ctx.cik, fld)
            if not t_avg and not b_avg:  # no number on any date in either build
                for date in sorted(wanted[fld], key=lambda d: (d is not None, d or "")):
                    skipped.append({"field": fld, "report_date": date, "why": TEXT_FIELD})
                continue
            if None in wanted[fld]:
                skipped.append({"field": fld, "report_date": None, "why": "a changed row with no report date"})
            for date in sorted(d for d in wanted[fld] if d is not None):
                # the norm is the BASELINE's: a package that scales the field on every date must not move its own yardstick
                others = [v for d, v in b_avg.items() if d != date]
                if len(others) < 2:
                    skipped.append({"field": fld, "report_date": date,
                                    "why": "fewer than 2 other report dates in the baseline"})
                    continue
                if date not in t_avg:
                    if all_lost.get((fld, date)):
                        skipped.append({"field": fld, "report_date": date, "why": F6_LOSS})
                    else:
                        skipped.append({"field": fld, "report_date": date,
                                        "why": "no trial average on the date and not every changed row there is a loss"})
                    continue
                norm = statistics.median(others)
                lo, hi = sorted((norm / factor, norm * factor))
                value, before = t_avg[date], b_avg.get(date)
                inside = lo <= value <= hi
                before_outside = before is not None and not lo <= before <= hi
                # the escape for a field already out of band holds only while the trial is no further from the norm
                escape = before_outside and _no_further(value, before, norm)
                checks.append({"field": fld, "report_date": date, "trial_average": value, "baseline_average": before,
                               "norm": norm, "band": [lo, hi], "baseline_outside": before_outside,
                               "ok": inside or escape})
    finally:
        b.close()
        if t is not None:
            t.close()
    unmeasured = [s for s in skipped if s["why"] not in (TEXT_FIELD, F6_LOSS)]
    evidence = {"checks": checks, "skipped": skipped, "unmeasured": unmeasured, "factor": factor}
    if not all(c["ok"] for c in checks):
        return GateResult("F7", "fail", evidence)
    if unmeasured:
        # a changed field whose size was not measured (too few dates, no report date, no trial average without a loss): F7 never
        # reads as passed on it, even when another field was checked
        evidence["why"] = "a changed numeric field was not size-checked: see unmeasured"
        return GateResult("F7", "not_applicable", evidence)
    if not checks:
        return GateResult("F7", "not_applicable", evidence)
    return GateResult("F7", "pass", evidence)


@gate("F8")
def f8_ties_kept(ctx) -> GateResult:
    if _trial_failed(ctx):
        return _not_built("F8")
    b = facts.open_db(ctx.base_db)
    try:
        base = facts.tied_blocks(b, ctx.cik)
    finally:
        b.close()
    t = facts.open_db(ctx.trial_db)
    try:
        trial = facts.tied_blocks(t, ctx.cik)
    finally:
        t.close()
    lost = base - trial
    evidence = {"baseline_tied": len(base), "trial_tied": len(trial), "no_longer_tied": _sorted_keys(lost)}
    return GateResult("F8", "fail" if lost else "pass", evidence)


@gate("F9")
def f9_citation(ctx) -> GateResult:
    lines = _lines(ctx)
    if not lines:
        return GateResult("F9", "not_applicable", {"why": "the package has no line"})
    results = _quote_checks(ctx, lines)
    evidence = {"lines": [ev for _, ev in results]}
    return GateResult("F9", "pass" if all(ok for ok, _ in results) else "fail", evidence)


ALL = (f1_allowed_edits, f2_locked_files, f3_build_and_tests, f4_finding_gone, f5_declared_changes, f6_no_value_lost, f7_size,
       f8_ties_kept, f9_citation)
BY_ID = {fn.gate_id: fn for fn in ALL}


def select(only=None) -> tuple:
    """ALL in order; with only, the gates whose id is in only. An id that names no gate is a ValueError."""
    if only is None:
        return ALL
    unknown = sorted(set(only) - set(BY_ID))
    if unknown:
        raise ValueError("no fix gate %s" % ", ".join(unknown))
    return tuple(fn for fn in ALL if fn.gate_id in set(only))
