"""Totals slice T8: the warehouse ledger's record script (ledger/record_decision.py) and the store's integrity.

The record script is the only writer of the real store; these tests drive its functions on temporary folders only.
"""
import json
import re
import subprocess
from pathlib import Path

import duckdb
import pytest

from ledger import record_decision as rd

WAREHOUSE = Path(__file__).resolve().parent.parent
FIXTURE_LEDGER = WAREHOUSE / "ci" / "fixture" / "ledger"

SEEN = '{"difference":"-1010","filed_value":"21928.5"}'


def decision(**over):
    base = {"finding_id": "int_block_finding:abc", "check": "int_block_finding", "cik": "0000000001",
            "kind": "proposal", "class": None, "fix_ref": None, "by": "agent:run1", "at": "2026-11-30", "seen": SEEN,
            "evidence": None, "reason": "a member printed twice"}
    base.update(over)
    return base


@pytest.fixture
def store(tmp_path):
    return tmp_path / "decisions", tmp_path / "decision_hashes.txt"


# -- the hash ------------------------------------------------------------------------------------------------------


def test_hash_equals_the_sql_macro_definition():
    """sha256 over the FIELDS joined by chr(31), null as '': the same in DuckDB (macro ledger_decision_hash), also for
    non-ASCII text and missing fields."""
    d = decision(reason="café crème", evidence=None)
    parts = ["" if d.get(f) is None else d[f] for f in rd.FIELDS]
    con = duckdb.connect()
    try:
        sql_hash = con.execute("select sha256(" + " || chr(31) || ".join("?" for _ in parts) + ")", parts).fetchone()[0]
    finally:
        con.close()
    assert rd.content_hash(d) == sql_hash


def test_macro_hashes_the_same_fields_in_the_same_order():
    macro = (WAREHOUSE / "macros" / "ledger.sql").read_text(encoding="utf-8")
    body = macro.split("macro ledger_decision_hash()")[1]
    columns = re.findall(r'coalesce\(("?\w+"?), \'\'\)', body)
    sql_to_field = {"disposition_class": "class", "decided_by": "by", "decided_at_text": "at", '"check"': "check"}
    assert tuple(sql_to_field.get(c, c) for c in columns) == rd.FIELDS


def test_a_changed_field_changes_the_hash():
    assert rd.content_hash(decision()) != rd.content_hash(decision(reason="a member printed twice."))
    assert rd.content_hash(decision()) != rd.content_hash(decision(seen=SEEN.replace("-1010", "-1011")))


# -- validation ----------------------------------------------------------------------------------------------------


def errors(**over):
    return rd.validate(decision(**over), rd.kinds(), rd.classes())


def test_the_lists_come_from_the_seeds():
    assert rd.kinds() == ["proposal", "disposition", "fix_recorded", "check_repair_request"]
    assert sorted(rd.classes()) == ["as_filed", "informational", "not_applicable"]


def test_a_valid_decision_of_each_kind():
    assert errors() == []
    assert errors(kind="proposal", **{"class": "as_filed"}) == []
    assert errors(kind="disposition", by="owner", evidence="page 12, row 40", **{"class": "as_filed"}) == []
    assert errors(kind="disposition", by="check:twin_sum", evidence="q_t6_5", **{"class": "informational"}) == []
    assert errors(kind="fix_recorded", by="owner", fix_ref="8a1cfa33") == []
    assert errors(kind="check_repair_request", by="owner") == []


def test_kind_and_class_must_be_in_their_lists():
    assert any("kind must be" in e for e in errors(kind="verdict"))
    assert any("class must be" in e for e in errors(kind="disposition", by="owner", evidence="p1", **{"class": "rule_problem"}))
    # a misfiring check is a kind, never a class
    assert any("class must be" in e for e in
               errors(kind="disposition", by="owner", evidence="p1", **{"class": "check_repair_request"}))
    assert any("allowed only on a disposition" in e for e in errors(kind="check_repair_request", by="owner",
                                                                    **{"class": "as_filed"}))


def test_a_disposition_needs_class_and_evidence():
    assert any("needs a class" in e for e in errors(kind="disposition", by="owner", evidence="p1"))
    assert any("needs evidence" in e for e in errors(kind="disposition", by="owner", **{"class": "as_filed"}))
    assert any("needs evidence" in e for e in errors(kind="disposition", by="owner", evidence="  ", **{"class": "as_filed"}))


def test_an_agent_only_proposes():
    assert any("agent may only" in e for e in errors(kind="disposition", evidence="p1", **{"class": "as_filed"}))
    assert any("agent may only" in e for e in errors(kind="check_repair_request"))
    assert any("agent may only" in e for e in errors(kind="fix_recorded", fix_ref="abc"))


def test_by_at_fix_ref_and_prefix():
    assert any("by must be" in e for e in errors(by="Owner"))
    assert any("by must be" in e for e in errors(by="agent:"))
    assert any("at must be" in e for e in errors(at="2026-13-01"))
    assert any("at must be" in e for e in errors(at="30/11/2026"))
    assert any("needs fix_ref" in e for e in errors(kind="fix_recorded", by="owner"))
    assert any("fix_ref is allowed only" in e for e in errors(fix_ref="abc"))
    assert any("not prefixed" in e for e in errors(finding_id="int_text_name_finding:abc"))
    assert any("reason is missing" in e for e in errors(reason=" "))
    assert any("seen is missing" in e for e in errors(seen=None))


def test_the_unit_separator_is_refused_in_any_field():
    """totals T12 (T8 review minor 6): the hash joins fields with chr(31); a field holding it is refused. FALSE POSITIVE:
    other control-free punctuation passes."""
    assert any("unit separator" in e for e in errors(reason="a\x1fb"))
    assert any("unit separator" in e for e in errors(kind="disposition", by="owner", evidence="p\x1f1", **{"class": "as_filed"}))
    assert errors(reason="a | b ; c") == []


def test_build_refuses_a_finding_the_last_build_did_not_produce():
    with pytest.raises(ValueError, match="not in the last build"):
        rd.build("int_block_finding:zzz", "proposal", "agent:r", "x", None)


def test_build_copies_check_cik_and_seen_from_the_finding():
    d = rd.build("c:f1", "proposal", "agent:r", "x", {"check": "c", "cik": "1", "seen": SEEN}, at="2026-11-30")
    assert (d["check"], d["cik"], d["seen"]) == ("c", "1", SEEN)


# -- append and verify ---------------------------------------------------------------------------------------------


def test_append_writes_one_line_and_its_hash(store):
    folder, hashes = store
    entry = rd.append(decision(), folder, hashes)
    lines = (folder / "2026-11.jsonl").read_text(encoding="utf-8").splitlines()
    assert len(lines) == 1 and json.loads(lines[0]) == entry
    assert set(entry) == rd.LINE_KEYS
    assert hashes.read_text(encoding="utf-8") == entry["decision_id"] + "\n"
    assert rd.verify(folder, hashes) == []
    assert not hashes.with_name(hashes.name + ".lock").exists()


def test_the_month_file_follows_at(store):
    folder, hashes = store
    rd.append(decision(), folder, hashes)
    rd.append(decision(at="2026-12-01"), folder, hashes)
    assert sorted(p.name for p in folder.glob("*.jsonl")) == ["2026-11.jsonl", "2026-12.jsonl"]
    assert rd.verify(folder, hashes) == []


def test_the_same_decision_twice_is_refused(store):
    folder, hashes = store
    rd.append(decision(), folder, hashes)
    with pytest.raises(ValueError, match="already recorded"):
        rd.append(decision(), folder, hashes)


def test_an_invalid_decision_writes_nothing(store):
    folder, hashes = store
    with pytest.raises(ValueError, match="nothing recorded"):
        rd.append(decision(kind="disposition", **{"class": "as_filed"}), folder, hashes)
    assert not folder.exists() and not hashes.exists()


def test_a_line_edited_in_place_is_found_and_blocks_appending(store):
    folder, hashes = store
    rd.append(decision(), folder, hashes)
    path = folder / "2026-11.jsonl"
    path.write_text(path.read_text(encoding="utf-8").replace("printed twice", "printed once"), encoding="utf-8")
    assert any("edited in place" in p for p in rd.verify(folder, hashes))
    with pytest.raises(ValueError, match="fails verification"):
        rd.append(decision(reason="another"), folder, hashes)


def test_a_deleted_line_is_found(store):
    folder, hashes = store
    rd.append(decision(), folder, hashes)
    rd.append(decision(reason="second"), folder, hashes)
    path = folder / "2026-11.jsonl"
    path.write_text(path.read_text(encoding="utf-8").splitlines()[0] + "\n", encoding="utf-8")
    assert any("has no line" in p for p in rd.verify(folder, hashes))


def test_a_line_added_by_hand_is_found(store):
    folder, hashes = store
    rd.append(decision(), folder, hashes)
    with open(folder / "2026-11.jsonl", "a", encoding="utf-8") as fh:
        fh.write(rd.line_text(decision(reason="by hand")) + "\n")
    assert any("hash not recorded" in p for p in rd.verify(folder, hashes))


def test_an_extra_key_is_found(store):
    folder, hashes = store
    entry = rd.append(decision(), folder, hashes)
    entry["note"] = "outside the hash"
    (folder / "2026-11.jsonl").write_text(json.dumps(entry, sort_keys=True) + "\n", encoding="utf-8")
    assert any("keys are not" in p for p in rd.verify(folder, hashes))


def test_verify_applies_the_contract_to_every_line(store):
    """totals T12 (T8 review minor 2): a line written by hand with its hash recorded, so that the append-only checks pass,
    is still caught when it breaks the contract (an agent recording a disposition). FALSE POSITIVE: a valid line written
    the same way passes verify."""
    folder, hashes = store
    folder.mkdir(parents=True)
    good = rd.line_text(decision())
    bad = rd.line_text(decision(kind="disposition", evidence="p1", reason="by hand", **{"class": "as_filed"}))
    (folder / "2026-11.jsonl").write_text(good + "\n", encoding="utf-8")
    hashes.write_text(json.loads(good)["decision_id"] + "\n", encoding="utf-8")
    assert rd.verify(folder, hashes) == []
    (folder / "2026-11.jsonl").write_text(good + "\n" + bad + "\n", encoding="utf-8")
    hashes.write_text(json.loads(good)["decision_id"] + "\n" + json.loads(bad)["decision_id"] + "\n", encoding="utf-8")
    problems = rd.verify(folder, hashes)
    assert problems == ["2026-11.jsonl:2: an agent may only record a proposal"]


def test_a_held_lock_refuses_a_second_writer(store):
    folder, hashes = store
    hashes.parent.mkdir(parents=True, exist_ok=True)
    lock = hashes.with_name(hashes.name + ".lock")
    lock.write_text("", encoding="utf-8")
    with pytest.raises(ValueError, match="another record"):
        rd.append(decision(), folder, hashes)
    assert not folder.exists()


# -- the command line against a database ---------------------------------------------------------------------------


def make_db(path):
    con = duckdb.connect(str(path))
    try:
        con.execute("""create table ledger_finding_attribute as
                       select 'int_block_finding:abc' as finding_id, 'disposable_citation' as kind""")
        con.execute('create table ledger_finding (finding_id varchar, "check" varchar, cik varchar, seen varchar)')
        con.execute("insert into ledger_finding values ('int_block_finding:abc', 'int_block_finding', '0000000001', ?)", [SEEN])
    finally:
        con.close()


def test_fix_only_disposition_refused_by_writer(tmp_path):
    db = tmp_path / "w.duckdb"
    make_db(db)
    with duckdb.connect(str(db)) as con:
        con.execute("update ledger_finding_attribute set kind = 'fix_only'")
    finding = rd.finding_from_db("int_block_finding:abc", db)
    with pytest.raises(ValueError, match="fix_only"):
        rd.build("int_block_finding:abc", "disposition", "owner", "reason", finding, cls="as_filed", evidence="p1")
    assert rd.build("int_block_finding:abc", "proposal", "agent:a", "review", finding)["kind"] == "proposal"


def test_command_line_records_with_seen_from_the_build(tmp_path, capsys):
    db = tmp_path / "w.duckdb"
    make_db(db)
    folder, hashes = tmp_path / "d", tmp_path / "h.txt"
    common = ["--db", str(db), "--store", str(folder), "--hashes", str(hashes)]
    assert rd.main(["record", "--finding-id", "int_block_finding:abc", "--kind", "disposition", "--class", "as_filed",
                    "--by", "owner", "--evidence", "page 3", "--reason", "filer's sum", "--at", "2026-11-30", *common]) == 0
    # totals T12 (T8 review minor 5): the script says when the database it copied seen from was last written
    assert "build read: " + str(db) + ", last written " in capsys.readouterr().out
    entry = json.loads((folder / "2026-11.jsonl").read_text(encoding="utf-8"))
    assert entry["seen"] == SEEN and entry["check"] == "int_block_finding" and entry["cik"] == "0000000001"
    # an unknown finding id and a dry run write nothing more
    assert rd.main(["record", "--finding-id", "int_block_finding:nope", "--kind", "proposal", "--by", "agent:r",
                    "--reason", "x", *common]) == 1
    assert rd.main(["record", "--finding-id", "int_block_finding:abc", "--kind", "proposal", "--by", "agent:r",
                    "--reason", "x", "--dry-run", *common]) == 0
    assert len(hashes.read_text(encoding="utf-8").splitlines()) == 1
    assert rd.main(["verify", "--store", str(folder), "--hashes", str(hashes)]) == 0


# -- the real store and the fixture store --------------------------------------------------------------------------


def test_the_real_store_is_intact():
    assert rd.verify() == []


def test_the_fixture_store_is_intact_and_has_one_decision_of_each_kind():
    folder, hashes = FIXTURE_LEDGER / "decisions", FIXTURE_LEDGER / "decision_hashes.txt"
    assert rd.verify(folder, hashes) == []
    lines, _ = rd.read_store(folder, hashes)
    assert {e["kind"] for e in lines} == set(rd.kinds())


def _git(*args):
    return subprocess.run(["git", *args], cwd=WAREHOUSE, capture_output=True, text=True, encoding="utf-8")


HASH_LIST_PATH = "warehouse/ledger/decision_hashes.txt"


def _ls_tree(ref, path_from_warehouse):
    """Repository-root paths under a path given from warehouse/ (git runs in warehouse/, where ls-tree reads paths
    relative to it; --full-name prints them from the root, as git show needs)."""
    return _git("ls-tree", "--full-name", "--name-only", ref, path_from_warehouse)


def _refs_holding_the_store():
    """The refs to compare with: HEAD, and dev where that branch exists here (a CI checkout has no dev). git must work:
    a failing git is an error, not a skip (totals T12, T8 review minor 1). A ref without the hash list is left out."""
    head = _git("rev-parse", "--verify", "HEAD")
    assert head.returncode == 0, "git does not work here: " + head.stderr.strip()
    refs = []
    for ref in ("HEAD", "dev"):
        if _git("rev-parse", "--verify", "--quiet", ref + "^{commit}").returncode != 0:
            continue
        listed = _ls_tree(ref, "ledger/decision_hashes.txt")
        assert listed.returncode == 0, listed.stderr.strip()
        if listed.stdout.strip():
            refs.append(ref)
    return refs


def test_the_committed_store_listing_sees_the_folder():
    """totals T12: before this fix the listing ran from warehouse/ with a root path and saw nothing, so the line check
    above compared nothing and passed. The committed decisions folder (it holds .gitkeep) must be listed."""
    listed = _ls_tree("HEAD", "ledger/decisions/")
    assert listed.returncode == 0 and "warehouse/ledger/decisions/.gitkeep" in listed.stdout.split()


def test_committed_decisions_are_kept_unchanged():
    """Append-only against the last commit and against dev: each ref's committed hash list is a prefix of today's, and
    every decision line committed there is still present, byte for byte apart from the line ending. Skips only when no
    ref holds the hash list yet."""
    refs = _refs_holding_the_store()
    if not refs:
        pytest.skip("the hash list is not committed yet")
    _, today = rd.read_store()
    now = set()
    for path in (WAREHOUSE / "ledger" / "decisions").glob("*.jsonl"):
        now |= {line.rstrip("\r") for line in path.read_text(encoding="utf-8").splitlines() if line.strip()}
    for ref in refs:
        shown = _git("show", ref + ":" + HASH_LIST_PATH)
        assert shown.returncode == 0, shown.stderr.strip()
        committed = [h for h in shown.stdout.splitlines() if h.strip()]
        assert today[:len(committed)] == committed, ref
        listed = _ls_tree(ref, "ledger/decisions/")
        assert listed.returncode == 0, listed.stderr.strip()
        for name in listed.stdout.split():
            if name.endswith(".jsonl"):
                for line in _git("show", ref + ":" + name).stdout.splitlines():
                    if line.strip():
                        assert line.rstrip("\r") in now, (ref, name)


ALLOWED_WRITERS = {WAREHOUSE / "ledger" / "record_decision.py", FIXTURE_LEDGER / "make_fixture_store.py",
                   Path(__file__).resolve(), WAREHOUSE / "ci" / "run_fixture_build.py",
                   # totals slice T9: the block agent's recorder. It records proposals only (any other kind is refused), fixes by
                   # to agent:<run id> itself (no --by option) and appends through record_decision's validation
                   # (pytests/test_block_agent.py).
                   WAREHOUSE / "scripts" / "totals" / "record_block_proposals.py"}
SKIPPED_TOP = {".venv", "data", "target", "logs", "dbt_packages"}
# A Python file that imports the record script's module (and so could call its append) or names the hash list. A shell
# script may run the record script's command line (that goes through main()), but may not name the hash list.
PY_WRITER = re.compile(r"\brecord_decision\b|decision_hashes")
SHELL_WRITER = re.compile(r"decision_hashes")
SHELL_SUFFIXES = {".ps1", ".sh", ".bat", ".cmd"}


def writers_outside_the_allowlist(root=WAREHOUSE):
    found = []
    for top in sorted(root.iterdir()):
        if top.name in SKIPPED_TOP or top.name.startswith("."):
            continue
        paths = [top] if top.is_file() else top.rglob("*")
        for path in paths:
            if "__pycache__" in path.parts or not path.is_file() or path.resolve() in ALLOWED_WRITERS:
                continue
            if path.suffix == ".py":
                pattern = PY_WRITER
            elif path.suffix in SHELL_SUFFIXES:
                pattern = SHELL_WRITER
            else:
                continue
            if pattern.search(path.read_text(encoding="utf-8", errors="replace")):
                found.append(path.relative_to(root).as_posix())
    return found


def test_no_other_file_writes_the_store():
    """Only the record script's own command line writes the real store: no other script imports record_decision (so none
    can call its append), names the hash list, or (shell) names the hash list. Allowed: the record script, the CI
    fixture generator, the CI runner and this test. append() itself has no default store (test below)."""
    assert writers_outside_the_allowlist() == []


def test_append_has_no_default_store():
    import inspect
    params = inspect.signature(rd.append).parameters
    assert params["store"].default is inspect.Parameter.empty
    assert params["hashes"].default is inspect.Parameter.empty


# -- every finding model is listed ---------------------------------------------------------------------------------


def test_every_finding_model_file_is_listed():
    files = {p.stem for p in (WAREHOUSE / "models").rglob("*_finding.sql")} - {"ledger_finding"}
    macro = (WAREHOUSE / "macros" / "ledger.sql").read_text(encoding="utf-8")
    listed = set(re.findall(r"'check': '(\w+)'", macro))
    assert files == listed
    assert len(files) >= 7


CHECK = "int_block_finding"


def judged(judge_list, **over):
    d = decision(by="judges:run-1", **{"kind": "disposition", "class": "as_filed", "evidence": "page 12", **over})
    return rd.validate(d, rd.kinds(), rd.classes(), judge_list)


def test_judges_may_close_a_finding_of_a_switched_on_check():
    assert judged([(CHECK, "close")]) == []
    assert judged([(CHECK, "fix")], kind="fix_recorded", fix_ref="abc123", **{"class": None}) == []
    assert judged([(CHECK, "fix")]) == ["judges are not switched on for this check and outcome"]


def test_judges_are_refused_for_a_check_not_switched_on():
    assert judged([]) == ["judges are not switched on for this check and outcome"]


def test_judges_may_not_request_a_check_repair():
    errs = judged([(CHECK, "close")], kind="check_repair_request", **{"class": None})
    assert errs == ["judges may only record a disposition or a fix_recorded"]


def test_judges_may_not_close_an_owner_finding():
    finding = {"check": CHECK, "cik": "0000000001", "seen": SEEN, "kind": "owner"}
    with pytest.raises(ValueError, match="judges may not close"):
        rd.build("int_block_finding:abc", "disposition", "judges:run-1", "r", finding, cls="as_filed", evidence="page 12")
    assert rd.build("int_block_finding:abc", "disposition", "owner", "r", finding, cls="as_filed", evidence="page 12")


def test_switched_on_and_off_dates(tmp_path):
    (tmp_path / "ledger_judge_check.csv").write_text(
        "check,outcome,switched_on,switched_off,evidence\na,close,2026-12-20,,q\nb,fix,2026-12-20,2027-01-10,q\n", encoding="utf-8")
    assert rd.judge_checks("2026-12-19", tmp_path) == []
    assert rd.judge_checks("2027-01-09", tmp_path) == [("a", "close"), ("b", "fix")]
    assert rd.judge_checks("2027-01-10", tmp_path) == [("a", "close")]


def test_no_check_is_switched_on_yet():
    assert rd.judge_checks("2999-01-01") == []


def _judge_seeds(tmp_path, rows):
    folder = tmp_path / "seeds"
    folder.mkdir()
    for name in ("ledger_decision_kind.csv", "ledger_disposition_class.csv"):
        (folder / name).write_bytes((rd.SEEDS / name).read_bytes())
    (folder / "ledger_judge_check.csv").write_text("check,outcome,switched_on,switched_off,evidence\n" + rows, encoding="utf-8")
    return folder


def _judge_store(tmp_path, at="2026-12-21"):
    d = decision(by="judges:run-1", kind="disposition", at=at, evidence="page 12", **{"class": "as_filed"})
    line = rd.line_text(d)
    folder, hashes = tmp_path / "decisions", tmp_path / "decision_hashes.txt"
    folder.mkdir()
    (folder / (at[:7] + ".jsonl")).write_text(line + "\n", encoding="utf-8")
    hashes.write_text(json.loads(line)["decision_id"] + "\n", encoding="utf-8")
    return folder, hashes


def test_verify_reads_the_judge_seed_it_is_given(tmp_path):
    for sub in ("on", "off", "early"):
        (tmp_path / sub).mkdir()
    folder, hashes = _judge_store(tmp_path)
    seeds_on = _judge_seeds(tmp_path / "on", CHECK + ",close,2026-12-20,,q\n")
    seeds_off = _judge_seeds(tmp_path / "off", "")
    seeds_early = _judge_seeds(tmp_path / "early", CHECK + ",close,2026-12-22,,q\n")
    assert rd.verify(folder, hashes, seeds_on) == []
    assert any("judges are not switched on" in p for p in rd.verify(folder, hashes, seeds_off))
    assert any("judges are not switched on" in p for p in rd.verify(folder, hashes, seeds_early))


@pytest.mark.parametrize("rows, message", [
    ("a,close,2026-12-2,,q\n", "switched_on"),
    ("a,close,2026-12-20,2027-1-10,q\n", "switched_off"),
    ("a,close,2026-12-20,2026-12-20,q\n", "after switched_on"),
    ("a,close,2026-12-20,2026-12-19,q\n", "after switched_on"),
    ("a,close,2026-13-45,,q\n", "switched_on"),
])
def test_judge_seed_dates_must_be_dates_in_order(tmp_path, rows, message):
    (tmp_path / "ledger_judge_check.csv").write_text("check,outcome,switched_on,switched_off,evidence\n" + rows, encoding="utf-8")
    with pytest.raises(ValueError, match=message):
        rd.judge_checks("2027-01-01", tmp_path)


def _judge_seeds_lines(tmp_path, lines):
    seeds = tmp_path / "seeds"
    seeds.mkdir()
    for name in ("ledger_decision_kind.csv", "ledger_disposition_class.csv"):
        (seeds / name).write_text((rd.SEEDS / name).read_text(encoding="utf-8"), encoding="utf-8")
    (seeds / "ledger_judge_check.csv").write_text("check,outcome,switched_on,switched_off,evidence\n" + "".join(lines),
                                                  encoding="utf-8")
    return seeds


def test_judge_switch_is_per_check_and_outcome(tmp_path):
    seeds = _judge_seeds_lines(tmp_path, ["int_rate_bound_finding,close,2026-12-01,,owner 2026-12-01\n"])
    assert rd.judge_checks("2026-12-02", seeds) == [("int_rate_bound_finding", "close")]
    d = {"finding_id": "int_rate_bound_finding:x", "check": "int_rate_bound_finding", "cik": "0000000001", "kind": "fix_recorded",
         "class": None, "fix_ref": "abc", "by": "judges:r1", "at": "2026-12-02", "seen": "s", "evidence": None, "reason": "r"}
    errs = rd.validate(d, rd.kinds(seeds), rd.classes(seeds), rd.judge_checks("2026-12-02", seeds))
    assert "judges are not switched on for this check and outcome" in errs
    d.update(kind="disposition", fix_ref=None, **{"class": "as_filed"}, evidence="page")
    assert rd.validate(d, rd.kinds(seeds), rd.classes(seeds), rd.judge_checks("2026-12-02", seeds)) == []


def test_an_unknown_outcome_in_the_seed_is_refused(tmp_path):
    seeds = _judge_seeds_lines(tmp_path, ["c,maybe,2026-12-01,,e\n"])
    with pytest.raises(ValueError, match="outcome"):
        rd.judge_checks("2026-12-02", seeds)


@pytest.mark.parametrize("kind, allowed", [("fix_only", True), ("disposable_citation", True), ("disposable", False),
                                           ("owner", False), ("to_confirm", False)])
def test_judges_fix_is_limited_by_finding_kind(kind, allowed):
    finding = {"check": "c", "cik": "0000000001", "seen": "s", "kind": kind}
    if allowed:
        assert rd.build("c:x", "fix_recorded", "judges:r1", "r", finding, fix_ref="abc")["kind"] == "fix_recorded"
    else:
        with pytest.raises(ValueError, match="judges may not record a fix"):
            rd.build("c:x", "fix_recorded", "judges:r1", "r", finding, fix_ref="abc")
