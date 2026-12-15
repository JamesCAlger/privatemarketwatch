"""Slice 6 S10b and S10c: the signatures seed bound to its recorded hash (ledger/record_signature.py) and the side-observations
store (ledger/record_observation.py).

The real seed and the real store are only checked here, never written: every write runs on temporary copies.
"""
import json
import shutil

import duckdb
import pytest

from ledger import record_observation as ro
from ledger import record_signature as rs

SEEDS = rs.WAREHOUSE / "seeds"


# -- S10b: the signatures seed --------------------------------------------------------------------------------------------------


def test_the_signatures_seed_matches_its_recorded_hash():
    problems = rs.check()
    assert problems == [], ("the signatures seed seeds/class_value_rule_signed.csv does not match ledger/signature_hash.txt. A "
                            "signature is recorded only with ledger/record_signature.py, on the owner's word; never edit the seed "
                            "by hand: %s" % problems)


def test_the_seed_is_lf_and_keeps_the_two_signatures_of_2026_12_14():
    data = rs.SEED.read_bytes()
    assert b"\r" not in data and data.endswith(b"\n")
    assert {"R2a", "R2b"} <= rs.signed_keys()


@pytest.fixture
def seed_copy(tmp_path):
    seed, hash_file = tmp_path / "class_value_rule_signed.csv", tmp_path / "signature_hash.txt"
    shutil.copyfile(rs.SEED, seed)
    shutil.copyfile(rs.HASH_FILE, hash_file)
    return seed, hash_file


def _sign(seed_copy, key="R3b", on="2026-12-20", instruction="sign R3b as written"):
    seed, hash_file = seed_copy
    return rs.sign(key, on, instruction, seed, hash_file, rs.RULES)


def test_the_copy_matches_its_hash_and_a_signature_is_appended_and_rehashed(seed_copy):
    seed, hash_file = seed_copy
    assert rs.check(seed, hash_file) == []
    before = seed.read_bytes()
    text = _sign(seed_copy, instruction='yes, sign "R3b"')
    after = seed.read_bytes()
    assert after.startswith(before) and after[len(before):] == text.encode("ascii") and b"\r" not in after
    assert text.startswith("R3b,owner,2026-12-20,") and 'quoted: ""yes, sign ""R3b"""' in text
    assert rs.check(seed, hash_file) == []
    assert rs.recorded_hash(hash_file) == rs.file_hash(seed)
    # the comment lines of the hash file are kept
    assert hash_file.read_text(encoding="utf-8").startswith("# Slice 6 S10b")


def test_a_signature_without_the_owners_instruction_is_refused(seed_copy):
    seed, _ = seed_copy
    before = seed.read_bytes()
    for empty in ("", "   "):
        with pytest.raises(ValueError, match="instruction, quoted, is required"):
            _sign(seed_copy, instruction=empty)
    assert seed.read_bytes() == before
    # and from the command line: no --instruction at all
    assert rs.main(["--rule-key", "R3b", "--signed-on", "2026-12-20", "--seed", str(seed),
                    "--hash-file", str(seed_copy[1])]) == 1
    assert seed.read_bytes() == before


def test_an_unknown_key_and_a_key_already_signed_are_refused(seed_copy):
    seed, _ = seed_copy
    before = seed.read_bytes()
    with pytest.raises(ValueError, match="not a rule key"):
        _sign(seed_copy, key="R9z")
    with pytest.raises(ValueError, match="already signed"):
        _sign(seed_copy, key="R2a")
    assert seed.read_bytes() == before


def test_a_bad_date_a_fund_name_and_a_second_line_are_refused(seed_copy):
    ciks, names = rs.fund_words()
    assert ciks and names
    with pytest.raises(ValueError, match="YYYY-MM-DD"):
        _sign(seed_copy, on="20/12/2026")
    with pytest.raises(ValueError, match="names a fund"):
        _sign(seed_copy, instruction="sign it for %s" % names[0])
    with pytest.raises(ValueError, match="names a fund"):
        _sign(seed_copy, instruction="sign it for cik 000%s" % ciks[0])
    with pytest.raises(ValueError, match="one line"):
        _sign(seed_copy, instruction="sign\nit")
    # FALSE POSITIVE: a CIK inside a longer number is not a fund; the plain instruction passes
    assert rs.names_a_fund("rows 9%s9 and the word programme" % ciks[0]) == []
    assert rs.validate("R3b", "2026-12-20", "sign R3b as written", seed_copy[0], rs.RULES) == []


def test_a_tampered_seed_fails_check_and_blocks_signing(seed_copy):
    seed, hash_file = seed_copy
    seed.write_bytes(seed.read_bytes().replace(b"\n", b"\r\n"))
    assert rs.check(seed, hash_file) != []
    assert rs.main(["--check", "--seed", str(seed), "--hash-file", str(hash_file)]) == 1
    with pytest.raises(ValueError, match="do not match the recorded hash"):
        _sign(seed_copy)
    # one changed character fails too
    shutil.copyfile(rs.SEED, seed)
    assert rs.check(seed, hash_file) == []
    seed.write_bytes(seed.read_bytes().replace(b"R2a,owner", b"R2a,0wner"))
    assert rs.check(seed, hash_file) != []


def test_check_on_the_real_files_passes_from_the_command_line():
    assert rs.main(["--check"]) == 0


# -- S10c: the side-observations store -------------------------------------------------------------------------------------------


@pytest.fixture
def store(tmp_path):
    return tmp_path / "side_observations.jsonl", tmp_path / "side_observation_hashes.txt"


def make_db(path, rows=3):
    con = duckdb.connect(str(path))
    try:
        con.execute("create table t (n integer)")
        con.execute("insert into t select * from range(%d)" % rows)
    finally:
        con.close()


def _raise(store, by="orchestrator", what="a principal looks scaled", at="2026-12-14"):
    s, h = store
    return ro.append(ro.raised(by, "0000000001", what, "docs/x.md", rows="one row", at=at), s, h)


def test_raise_writes_one_line_and_its_hash(store):
    s, h = store
    entry = _raise(store)
    assert entry["observation_id"] == ro.observation_id("2026-12-14", "orchestrator", "a principal looks scaled")
    line = json.loads(s.read_text(encoding="utf-8"))
    assert set(line) == ro.LINE_KEYS and line["state"] == "to_confirm" and line["line_id"] == ro.line_hash(line)
    assert h.read_text(encoding="utf-8").split() == [line["line_id"]]
    assert ro.verify(s, h) == []
    # the same observation raised twice is refused
    with pytest.raises(ValueError):
        _raise(store)


@pytest.mark.parametrize("sql", [
    "select n::varchar as match_id from t",
    "select 'A' as accession, n::varchar as context_id from t order by n",
])
def test_confirmation_by_the_raiser_is_refused(store, tmp_path, sql):
    s, h = store
    oid = _raise(store)["observation_id"]
    db, query = tmp_path / "w.duckdb", tmp_path / "q.sql"
    make_db(db)
    query.write_text(sql, encoding="utf-8")
    with pytest.raises(ValueError, match="may not confirm"):
        ro.confirm(oid, "orchestrator", query, s, h, db)
    assert len(h.read_text(encoding="utf-8").split()) == 1
    # another agent may; the count is the rows the query returned
    entry = ro.confirm(oid, "agent:r2", query, s, h, db, at="2026-12-15")
    assert entry["state"] == "confirmed" and entry["count"] == "3" and entry["query"].endswith("q.sql")
    assert ro.verify(s, h) == []
    # once confirmed, neither a second confirmation nor a rejection is accepted
    with pytest.raises(ValueError, match="already confirmed"):
        ro.confirm(oid, "agent:r3", query, s, h, db)
    with pytest.raises(ValueError, match="already confirmed"):
        ro.append(ro.rejected(oid, "owner", "no", at="2026-12-16"), s, h)


@pytest.mark.parametrize("sql", [
    "select count(*) from t where false",
    "select count(*) as match_id from t",
    "select 'duplicate' as match_id from t",
    "select null::varchar as match_id",
])
def test_confirmation_needs_detail_rows(store, tmp_path, sql):
    oid = _raise(store)["observation_id"]
    db, query = tmp_path / "w.duckdb", tmp_path / "q.sql"
    make_db(db)
    query.write_text(sql, encoding="utf-8")
    before = ro.read_store(*store)
    with pytest.raises(ValueError, match="nothing recorded"):
        ro.confirm(oid, "agent:r2", query, *store, db)
    assert ro.read_store(*store) == before


def test_confirmation_without_a_query_or_with_an_empty_result_is_refused(store, tmp_path):
    s, h = store
    oid = _raise(store)["observation_id"]
    db, query = tmp_path / "w.duckdb", tmp_path / "q.sql"
    make_db(db)
    with pytest.raises(ValueError, match="needs the confirming query"):
        ro.confirm(oid, "agent:r2", None, s, h, db)
    assert ro.main(["confirm", "--id", oid, "--by", "agent:r2", "--db", str(db), "--store", str(s), "--hashes", str(h)]) == 1
    query.write_text("select n::varchar as match_id from t where n > 99", encoding="utf-8")
    with pytest.raises(ValueError, match="returned no row"):
        ro.confirm(oid, "agent:r2", query, s, h, db)
    # a hand-made confirmation line with no query fails validation too
    with pytest.raises(ValueError, match="needs the confirming query's path"):
        ro.append(ro.confirmed(oid, "agent:r2", None, 3, at="2026-12-15"), s, h)
    assert len(h.read_text(encoding="utf-8").split()) == 1


def test_rejection_needs_a_reason_and_the_line_stays(store):
    s, h = store
    oid = _raise(store)["observation_id"]
    with pytest.raises(ValueError, match="needs a reason"):
        ro.append(ro.rejected(oid, "owner", None, at="2026-12-15"), s, h)
    assert ro.main(["reject", "--id", oid, "--by", "owner", "--reason", "the page prints it", "--at", "2026-12-15",
                    "--store", str(s), "--hashes", str(h)]) == 0
    lines, recorded = ro.read_store(s, h)
    assert [e["state"] for e in lines] == ["to_confirm", "rejected"] and len(recorded) == 2
    assert ro.states(lines, recorded)[oid]["state"] == "rejected"
    assert ro.verify(s, h) == []


def test_an_edited_deleted_or_hand_added_line_is_found(store):
    s, h = store
    _raise(store)
    _raise(store, what="a second thing")
    text = s.read_text(encoding="utf-8")
    s.write_text(text.replace("a second thing", "a changed thing"), encoding="utf-8", newline="\n")
    assert any("edited in place" in p for p in ro.verify(s, h))
    s.write_text(text.splitlines()[0] + "\n", encoding="utf-8", newline="\n")
    assert any("a line was deleted" in p for p in ro.verify(s, h))
    s.write_text(text, encoding="utf-8", newline="\n")
    extra = ro.line_text(ro.raised("owner", "none", "added by hand", "docs/y.md", at="2026-12-15"))
    s.write_text(text + extra + "\n", encoding="utf-8", newline="\n")
    assert any("hash not recorded" in p for p in ro.verify(s, h))
    with pytest.raises(ValueError, match="fails verification"):
        _raise(store, what="a third thing")


def test_a_confirmation_by_the_raiser_written_by_hand_fails_verify(store):
    s, h = store
    oid = _raise(store)["observation_id"]
    line = ro.line_text(ro.confirmed(oid, "orchestrator", "q.sql", 2, at="2026-12-15"))
    with open(s, "a", encoding="utf-8", newline="\n") as fh:
        fh.write(line + "\n")
    with open(h, "a", encoding="utf-8", newline="\n") as fh:
        fh.write(json.loads(line)["line_id"] + "\n")
    assert any("confirmed by its raiser" in p for p in ro.verify(s, h))


def test_the_contract_on_one_line():
    ok = ro.raised("orchestrator", "0000000001;0000000002", "seen", "docs/x.md", at="2026-12-14")
    assert ro.validate(ok) == []
    assert ro.validate({**ok, "cik": "Some Fund"})
    assert ro.validate({**ok, "by": "someone"})
    assert ro.validate({**ok, "evidence": None})
    assert ro.validate({**ok, "what": "changed after the id"})
    assert ro.validate({**ok, "count": "3"})
    assert ro.validate(ro.confirmed("x", "agent:r", "q.sql", 0, at="2026-12-15"))
    assert ro.validate(ro.rejected("x", "owner", "", at="2026-12-15"))


def test_the_real_store_is_intact():
    assert ro.verify() == []


def test_append_has_no_default_store():
    import inspect
    params = inspect.signature(ro.append).parameters
    assert params["store"].default is inspect.Parameter.empty and params["hashes"].default is inspect.Parameter.empty
    params = inspect.signature(rs.sign).parameters
    assert all(params[p].default is inspect.Parameter.empty for p in ("seed", "hash_file", "rules"))
