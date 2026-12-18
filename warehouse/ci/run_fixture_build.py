"""The CI fixture build: parse the fixture filings, load the fixture readings, build and test with dbt. See README.md.

Usage (from anywhere; the same command locally and in CI):
  <python> warehouse/ci/run_fixture_build.py [--work DIR]

<python> is the interpreter that has dbt installed beside it (warehouse/.venv locally, the job's Python in CI).
Everything is written under the work folder (default: a new temporary folder): the filed layer, the readings, the
schema-only stand-ins for data/output, the DuckDB file, dbt's target and log folders. Nothing in the repository is
written, and nothing under data/ or warehouse/data/ is read. Exit code 0 only when every step passes.
"""
import argparse
import csv
import json
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import duckdb

HERE = Path(__file__).resolve().parent
WAREHOUSE = HERE.parent
REPO = WAREHOUSE.parent
FIXTURE = HERE / "fixture"
STEP_TIMEOUT = 900  # seconds per step; the whole build takes well under a minute
FORBIDDEN = [REPO / "data", WAREHOUSE / "data", WAREHOUSE / "target"]

# What dbt runs, in three steps (README.md, "What it covers"). The selection lives here only.
# 1. dbt run: the views the unit tests of cmp_row_set and cmp_excluded_quarter read their column types from, built over
#    empty stand-ins of the pipeline's files. Nothing else reads them.
UNIT_TEST_INPUTS = ["stg_v05_scope", "stg_holdings", "stg_fund_financials"]
# 2. dbt build: everything that builds from the filed layer, the readings and the seeds alone, with every data test
#    whose parents are all in that set (--indirect-selection cautious; a test that also reads a model left out, such
#    as stg_holdings, is left out) and four hand-written tests that read no model. Baseline tests are left out: their
#    ceilings are measured on real data. The hand-written tests named singly read no model (filed_one_filing_row_per_
#    folder reads the filed folder itself), so no model selection brings them in. Left out by not being selected: every model that reads data/output (the step
#    1 staging views other than the unit-test inputs, the marts, cmp_row_set, cmp_excluded_quarter).
BUILD_SELECT = [
    "path:models/staging/filed", "path:models/staging/readings", "path:models/staging/stg_v05_scope.sql",
    # totals slice T6: the holdout record (scripts/totals/holdout_2026-11-30.csv, inside warehouse/); no fixture filing is
    # in it, so every fixture block is 'unlisted'
    "path:models/staging/stg_totals_holdout.sql",
    # totals slice T7: the seeded errors and their expectations, from the fixture's own two files (var below)
    "path:models/staging/stg_totals_seeded_error.sql", "path:models/staging/stg_totals_seeded_error_expected.sql",
    # text slice I task I5b: production's company cache, here the fixture's own small file copied into the work folder's output (step
    # (b) below), and the macro cases of the company key (a hand-written test that reads no model)
    "path:models/staging/stg_company_gics.sql", "path:tests/company_name_key_cases.sql",
    "resource_type:seed", "path:models/staging/stg_fx_rate.sql", "path:models/intermediate/*/int_*.sql",
    # slice 6 S2 and S3: the observation tables and the warehouse's own mart read int_* models only (their pinned count test is
    # tagged baseline_ceiling and left out below)
    "path:models/observation", "path:models/marts_warehouse",
    # totals slice T8: the ledger over the fixture's findings and the fixture's own decisions store (vars below), and the
    # test that every finding model is listed (it reads the graph, no model)
    "path:models/ledger", "path:tests/ledger_finding_models_listed.sql",
    # slice 7 Task 6: the build history view and its expectation (the expectation reads no model while the view is off)
    "path:tests/ci_fixture_expected_build_change.sql",
    # slice 7 Part 2 Task 5: the clearing event log views (path:models/ledger above) and their expectation (reads no model while off)
    "path:tests/ci_fixture_expected_clearing_events.sql",
    "path:tests/int_source_row_text_patterns.sql", "path:tests/concept_release_unmatched_fixture.sql",
    "path:tests/concept_rule_namespace_gaps_fixture.sql", "path:tests/filed_one_filing_row_per_folder.sql",
]
# Generic baseline tests tagged baseline_ceiling (slice 5 Task 3: the correction counts) sit on int_* models, so their
# path is the models' yml; the tag leaves them out as path:tests/baseline_*.sql leaves out the hand-written ones.
BUILD_EXCLUDE = ["path:tests/baseline_*.sql", "tag:baseline_ceiling"]
# Slice 6 S5 and S10a (2026-12-14): the finding models by reason, rule key and absent-rate group whose ids step (d) compares across
# two builds, as it does the older finding models
S5_FINDING_MODELS = ["int_unresolved_value_finding", "int_owner_rule_pending_finding", "int_absent_rate_finding"]
# Slice 6 (2026-12-15, owner checkpoint 2): the nine S6 check findings (renamed from *_finding_draft when they entered the ledger) and
# the S5/S10 findings over existing data. Their ids are compared across two builds like the others; a model with no fixture rows is
# compared too (two empty lists are equal) and reported as such, since the fixture was not built to trip every check.
S6_FINDING_MODELS = ["int_rate_bound_finding", "int_page_tag_differs_finding", "int_concept_set_changed_finding",
                     "int_rate_legs_finding", "int_negative_value_finding", "int_value_ratio_finding", "int_foreign_unit_finding",
                     "int_equity_shares_finding", "int_past_maturity_accruing_finding", "int_unresolved_row_finding",
                     "int_correction_not_applied_finding", "int_status_tag_only_finding",
                     "int_commitment_table_finding",
                     # slice 6 S5 (2026-12-15, owner ruling 2026-12-14): industry fills from another filing under a non-industry heading
                     "int_industry_fill_other_filing_finding",
                     # slice 6 S7 (2026-12-15): two former warning tests made finding sources
                     "int_label_unparsed_finding", "int_reference_rate_unread_finding",
                     # slice 6 S10c (2026-12-15): the side observations to confirm; the fixture's own small store holds one
                     "int_side_observation_finding"]
# 2b. dbt run --empty: the two comparison models the cmp_amount and cmp_rate unit tests read (slice 3 Task 4 fix round
#     1; cmp_rate since slice 4 Task 4), built with no rows over the stand-ins, only so the unit tests can read their
#     column types. No test of theirs runs here; cmp_amount and cmp_rate themselves are not built in CI.
EMPTY_UNIT_TEST_INPUTS = ["cmp_row_set", "cmp_excluded_quarter"]
# 3. dbt test: every unit test (dbt build runs a unit test only when its model is built, so those of the two cmp
#    models need this step; the int_* ones run again, which costs seconds) and the one baseline whose ceiling is a
#    rule, not a measurement: production_wrapper_changed (0), here on the fixture's wrapper copy and its stand-in, and
#    wrapper_copy_changed_since_load (0), the fixture's copy against the hash the loader recorded in step (b), and
#    correction_store_changed_since_load (0), the fixture's corrections folder against the hashes recorded in step (b)
#    (slice 7).
TEST_SELECT = ["test_type:unit", "path:tests/baseline_production_wrapper_changed.sql",
               "path:tests/baseline_wrapper_copy_changed_since_load.sql",
               "path:tests/baseline_correction_store_changed_since_load.sql"]


def _inside(path, folder):
    try:
        path.relative_to(folder.resolve())
        return True
    except ValueError:
        return False


def _run(name, cmd, cwd, env):
    print(f"== {name}: {' '.join(str(c) for c in cmd)}", flush=True)
    result = subprocess.run([str(c) for c in cmd], cwd=cwd, env=env, timeout=STEP_TIMEOUT)
    if result.returncode != 0:
        print(f"== {name} FAILED (exit {result.returncode})", flush=True)
        sys.exit(result.returncode)


# Tests that must appear in the build's run_results with status pass. dbt only WARNS about a test whose ref names a model that does not
# exist and drops the test from the build, so a deleted or renamed model would leave the build green with the test unrun.
MUST_RUN = ["test.warehouse.ci_fixture_expected_clearing_events"]


def assert_tests_ran(run_results_path, unique_ids=MUST_RUN):
    """Exit with a message unless every unique_id is in the run_results file with status pass."""
    results = {r["unique_id"]: r["status"] for r in json.loads(Path(run_results_path).read_text(encoding="utf-8"))["results"]}
    bad = {u: results.get(u, "not run") for u in unique_ids if results.get(u) != "pass"}
    if bad:
        print(f"== tests that must run and pass did not: {bad}", flush=True)
        sys.exit(1)


def _dbt():
    folder = Path(sys.executable).parent
    for name in ("dbt.exe", "dbt"):
        if (folder / name).exists():
            return folder / name
    found = shutil.which("dbt")
    if not found:
        sys.exit("dbt is not installed beside this Python or on PATH")
    return Path(found)


def _empty_holdings(columns_csv, out_path):
    """An empty Parquet file with the column names and types listed in columns_csv (no rows)."""
    with open(columns_csv, encoding="utf-8", newline="") as fh:
        cols = [(r["column_name"], r["column_type"]) for r in csv.DictReader(fh)]
    select = ", ".join(f'cast(null as {t}) as "{n}"' for n, t in cols)
    target = out_path.as_posix().replace("'", "''")
    con = duckdb.connect()
    try:
        con.execute(f"copy (select {select} limit 0) to '{target}' (format parquet)")
    finally:
        con.close()


def _finding_ids(db_path, model="int_text_name_finding"):
    """The sorted finding ids of a finding model (int_text_name_finding, or since text slice C task C4 int_text_class_finding) in a
    fixture database (an empty list is a failure to the caller)."""
    con = duckdb.connect(Path(db_path).as_posix(), read_only=True)
    try:
        return [r[0] for r in con.execute(f"select finding_id from main.{model} order by 1").fetchall()]
    finally:
        con.close()


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--work", help="empty or new folder for every output (default: a new temporary folder)")
    args = p.parse_args(argv)

    work = Path(args.work).resolve() if args.work else Path(tempfile.mkdtemp(prefix="warehouse_ci_"))
    if any(_inside(work, f) for f in FORBIDDEN + [FIXTURE]):
        sys.exit(f"work folder {work} is inside the repository's data, target or fixture folder")
    work.mkdir(parents=True, exist_ok=True)
    if any(work.iterdir()):
        sys.exit(f"work folder {work} is not empty")
    print(f"work folder: {work}", flush=True)

    env = dict(os.environ)
    env["PYTHONPATH"] = str(WAREHOUSE)
    env["DBT_SEND_ANONYMOUS_USAGE_STATS"] = "false"
    env["WAREHOUSE_CI_DUCKDB"] = (work / "ci.duckdb").as_posix()
    scope = FIXTURE / "scope.json"

    # (a) the fixture filings into a filed layer
    _run("parse", [sys.executable, "-m", "filed_parser", "--raw", FIXTURE / "raw", "--out", work / "filed",
                   "--scope-file", scope], WAREHOUSE, env)
    # (b) the fixture wrapper copy, its production stand-in and row stores into readings
    _run("load readings", [sys.executable, "-m", "readings_loader", "--out", work / "readings", "--scope-file", scope,
                           "--wrappers", FIXTURE / "wrappers", "--production-wrappers", FIXTURE / "production_wrappers",
                           "--corrections", FIXTURE / "corrections"], WAREHOUSE, env)
    # Schema-only stand-ins for data/output: read only to give the unit tests' input views their column types.
    output = work / "output"
    output.mkdir()
    _empty_holdings(FIXTURE / "output" / "private_markets_holdings.columns.csv", output / "private_markets_holdings.parquet")
    shutil.copyfile(FIXTURE / "output" / "fund_financials.csv", output / "fund_financials.csv")
    # text slice I task I5b: a small company cache (same columns as production's data/output/company_gics_cache.csv) for
    # stg_company_gics: one hit, one 'Other' entry, one entry copied from a printed industry; the fixture's other issuers miss
    shutil.copyfile(FIXTURE / "output" / "company_gics_cache.csv", output / "company_gics_cache.csv")

    # (c) dbt, on its own target and database file, with every path from --vars
    dbt_vars = json.dumps({
        "filed_dir": (work / "filed").as_posix(),
        "readings_dir": (work / "readings").as_posix(),
        "thresholds_file": scope.as_posix(),
        "output_dir": output.as_posix(),
        # the wrapper drift view hashes these files at build time (stg_wrapper_drift)
        "wrappers_dir": (FIXTURE / "wrappers").as_posix(),
        "production_wrappers_dir": (FIXTURE / "production_wrappers").as_posix(),
        # the corrections drift view hashes this folder's files at build time (stg_correction_store_drift); the same folder
        # step (b) loads
        "corrections_dir": (FIXTURE / "corrections").as_posix(),
        # stg_fx_rate reads this small committed rate file (same columns as the FRED H.10 file production uses)
        "fx_rate_file": (FIXTURE / "fx_rates.csv").as_posix(),
        # totals slice T7: the seeded errors of the fixture (int_block_seeded_trial): one case of each kind on invented rows,
        # in place of the project's cases on the five funds' filings, which the fixture does not hold
        "totals_seeded_error_file": (FIXTURE / "totals_seeded_errors.csv").as_posix(),
        "totals_seeded_error_expected_file": (FIXTURE / "totals_seeded_errors_expected.csv").as_posix(),
        # totals slice T8: the fixture's own small decisions store (one decision of each kind against fixture findings,
        # written by fixture/ledger/make_fixture_store.py), in place of the project's store
        "ledger_decisions_dir": (FIXTURE / "ledger" / "decisions").as_posix(),
        "ledger_hashes_file": (FIXTURE / "ledger" / "decision_hashes.txt").as_posix(),
        # slice 6 S10c: the side-observations store and its hash list: the fixture's own (written by
        # fixture/ledger/make_side_observation_store.py: one observation to confirm, one rejected), never the project's real store
        "ledger_side_observations_file": (FIXTURE / "ledger" / "side_observations.jsonl").as_posix(),
        "ledger_side_observation_hashes_file": (FIXTURE / "ledger" / "side_observation_hashes.txt").as_posix(),
        # switches on tests/ci_fixture_expected_roles.sql (the role each fixture context must get),
        # tests/ci_fixture_expected_amounts.sql (the amount each fixture position field must get) and
        # tests/ci_fixture_expected_rates.sql (the rate fields and maturity date, slice 4 Task 5)
        "ci_fixture": True,
        # slice 7 Task 6: the build history view, over the fixture's two history files (tests/ci_fixture_expected_build_change.sql)
        "build_history_enabled": True,
        "build_history_dir": (FIXTURE / "build_history").as_posix(),
        # slice 7 Part 2 Task 5: the clearing event log views, over the fixture's one batch folder (tests/ci_fixture_expected_clearing_events.sql)
        "clearing_events_enabled": True,
        "clearing_events_dir": (FIXTURE / "runs").as_posix(),
        # text slice L task L10: the unparsed-label ceiling per fund (tests/int_label_unparsed_fund_ceiling.sql). The project's var holds
        # the five funds' measured ceilings; the fixture's third fund has one label that is unparsed on purpose (head_brand_not_found:
        # c-3, its brand is not the printed brand). A command-line var replaces the whole var, so the five are not listed here.
        # Final fix wave: the var is keyed by cik, then unparsed reason (counted after corrections, by reason).
        "label_unparsed_max": {"0000000003": {"head_brand_not_found": 1}},
        # final fix wave: positions published after corrections with no printed row (tests/int_name_corrected_no_page_row_fund_ceiling.sql).
        # L11 part B: the fixture's two (c-27, a correction supplies its fair value; c-91, an added row) are placed on their printed rows
        # after corrections (int_name_corrected_page_cell), so 2 -> 0
        "name_no_page_row_max": {"0000000001": 0},
        # text slice C task C3: published instrument texts with no class_text rule (tests/class_text_unmapped_fund_ceiling.sql). The
        # fixture's third fund leaves 'First Lien Secured Debt - Revolver' unmapped on purpose, so the ceiling test runs on a real
        # unmapped text; the project's var (the five funds, all 0) is replaced by this one.
        "class_text_unmapped_max": {"0000000003": 1},
        # text slice C task C4: the class read ceilings on the fixture (the project's vars hold the five funds' and are replaced). Fund 1:
        # 12 positions with no category (fix round 1: 7 more take the label's category, ruling 16; c-27 and c-91, read after corrections,
        # have no instrument text and no label class); fund 2: its one position (no class rule). Fund 3: c-2 and c-3 hold the
        # heading's type (cell_differs_from_heading, the fixture's differ).
        "class_no_category_max": {"0000000001": 12, "0000000002": 1},
        # C12: and c-2, c-3 and c-4 each hold the farther heading Software as a superseded section (its category conflicts with Zephyr's)
        "class_held_max": {"cell_differs_from_heading": {"0000000003": 2}, "superseded_section_heading": {"0000000003": 3}},
        # C8: fund 1 has one K1 (c-21: a loan from the label, no terms) and one K4 (c-31: an equity position with a principal)
        "class_constraint_fail_max": {"K1": {"0000000001": 1}, "K4": {"0000000001": 1}},
        # C9: c-31 (the K4 position, an equity position with a principal) is the fixture's one class-dependent candidate (rule R1d, its
        # principal and dollar principal); nothing is applied (the sign-off seed is empty)
        "class_value_candidate_max": {"R1d": {"0000000001": 1}},
        # text slice I task I1: published positions with no industry_heading rule in force (tests/industry_heading_unmatched_fund_ceiling.sql).
        # Funds 1 and 3 have one rule each (level 0); fund 2 declares nothing on purpose, so its one position matches no rule.
        "industry_heading_unmatched_max": {"0000000002": 1},
        # text slice I task I2: published positions with no industry_text / no industry_filled (tests/industry_text_missing_fund_ceiling.sql,
        # tests/industry_filled_missing_fund_ceiling.sql). Fund 1: 5 positions with no heading at level 0 (c-3, c-4, c-40, c-41, c-42)
        # and no issuer under an industry elsewhere; fund 2: its one position (no rule). The fixture has no production rows.
        # Task I9: fund 1 also 3 positions under "Cash and cash equivalents", a not_industry entry of its rule (c-10, c-12, c-13; no
        # issuer of theirs sits under an industry, so the fill leaves them empty): 5 -> 8.
        "industry_text_missing_max": {"0000000001": 8, "0000000002": 1},
        # text slice F task F7: the fixture's two footnote links found by one route for a cause that is under a ceiling
        # (tests/int_position_footnote_difference_fund_ceiling.sql): c-40 is tagged to footnote (1) and prints no marker;
        # footnote (2) is tagged to no position, so c-41 has it by its marker only. tests/ci_fixture_expected_footnotes.sql
        # states every case.
        "footnote_route_difference_max": {"0000000001": {"tag_without_marker": 1, "footnote_tags_reach_no_position": 1}},
        # the project's ceilings for the five real funds do not apply to the fixture: none of these may occur in it
        "footnote_mark_unresolved_max": {}, "footnote_label_missing_max": {}, "footnote_unclassified_max": {},
        "status_check_not_tied_max": {},
        "industry_filled_missing_max": {"0000000001": 8, "0000000002": 1},
        # text slice I task I5: positions with an industry_filled and no industry_gics rule (tests/industry_gics_unmapped_fund_ceiling.sql).
        # Fund 1 maps Technology (5 positions, its one rule); its other 16 (Healthcare 3, Gamma Holdings 6, Cash and cash
        # equivalents 3, Theta Group 4) have no rule. Fund 3: Zephyr, 3 positions, no rule.
        # Task I9: the 3 cash positions now have no industry_filled, so they are no_industry, not unmapped: fund 1 16 -> 13.
        "industry_gics_unmapped_max": {"0000000001": 13, "0000000003": 3},
        # text slice I task I5b: positions whose issuer key the fixture's company cache does not hold
        # (tests/company_gics_no_cache_entry_fund_ceiling.sql). The fixture cache holds four of fund 1's issuers (Pavo, Quill with 2
        # positions, Rowan, Sable Health: 5 positions), so fund 1's other 21 positions, fund 2's one and fund 3's three miss.
        "company_gics_no_cache_entry_max": {"0000000001": 21, "0000000002": 1, "0000000003": 3},
        "class_no_value_max": {"category": {"0000000001": 10, "0000000002": 1},
                               "lien": {"0000000001": 7},
                               "instrument_type": {"0000000001": 14, "0000000002": 1}},
    })
    common = ["--profiles-dir", ".", "--target", "ci", "--target-path", work / "target", "--log-path", work / "logs",
              "--vars", dbt_vars, "--no-version-check"]
    dbt = _dbt()
    _run("dbt run (unit-test input views)", [dbt, "run", "--select", *UNIT_TEST_INPUTS, *common], WAREHOUSE, env)
    _run("dbt build (fixture selection)", [dbt, "build", "--select", *BUILD_SELECT, "--exclude", *BUILD_EXCLUDE,
                                           "--indirect-selection", "cautious", *common], WAREHOUSE, env)
    assert_tests_ran(work / "target" / "run_results.json")
    _run("dbt run --empty (inputs of the cmp_amount unit test)", [dbt, "run", "--empty", "--select",
                                                                   *EMPTY_UNIT_TEST_INPUTS, *common], WAREHOUSE, env)
    _run("dbt test (unit tests, wrapper drift)", [dbt, "test", "--select", *TEST_SELECT, *common], WAREHOUSE, env)

    # (d) text slice L task L10: the name finding ids across two builds of the fixture. The second build starts from the fixture
    #     again (parse, load, dbt on a new database file) and builds the finding model and everything it reads, without tests.
    #     The ids must be the same set: an id is a function of the finding's rules and fund alone (int_text_name_finding). The
    #     rate findings (int_text_rate_finding) are not compared: the fixture has no rate text rule, so that model has no rows.
    ids_first = _finding_ids(work / "ci.duckdb")
    second = work / "second"
    second.mkdir()
    env2 = dict(env)
    env2["WAREHOUSE_CI_DUCKDB"] = (second / "ci.duckdb").as_posix()
    _run("second parse", [sys.executable, "-m", "filed_parser", "--raw", FIXTURE / "raw", "--out", second / "filed",
                          "--scope-file", scope], WAREHOUSE, env2)
    _run("second load readings", [sys.executable, "-m", "readings_loader", "--out", second / "readings",
                                  "--scope-file", scope, "--wrappers", FIXTURE / "wrappers",
                                  "--production-wrappers", FIXTURE / "production_wrappers",
                                  "--corrections", FIXTURE / "corrections"], WAREHOUSE, env2)
    vars2 = json.loads(dbt_vars)
    vars2["filed_dir"] = (second / "filed").as_posix()
    vars2["readings_dir"] = (second / "readings").as_posix()
    common2 = ["--profiles-dir", ".", "--target", "ci", "--target-path", second / "target", "--log-path", second / "logs",
               "--vars", json.dumps(vars2), "--no-version-check"]
    # text slice C task C4: the class finding ids are compared the same way (the fixture has one class finding: fund 3's differing type)
    class_first = _finding_ids(work / "ci.duckdb", "int_text_class_finding")
    # text slice C task C8: and the class constraint finding ids (the fixture has two)
    constraint_first = _finding_ids(work / "ci.duckdb", "int_text_class_constraint_finding")
    # totals slice T3: and the printed-total-row finding ids (the fixture has four: c-19, c-22, c-26, c-44)
    total_row_first = _finding_ids(work / "ci.duckdb", "int_page_total_row_finding")
    # totals slice T6: and the block finding ids (block_not_tied, block_empty, layout_not_described)
    block_first = _finding_ids(work / "ci.duckdb", "int_block_finding")
    # row coverage (2026-12-01): and the row coverage finding ids (the fixture has three: funds 1, 2 and 3 at 2026-03-31)
    coverage_first = _finding_ids(work / "ci.duckdb", "int_row_coverage_finding")
    # text slice I task I9: and the industry finding ids (the fixture has one: fund 3's tied "Total Software" block names another
    # industry than the level-0 headings its positions read)
    industry_first = _finding_ids(work / "ci.duckdb", "int_industry_finding")
    # slice 6 S5 and S10a (2026-12-14): and the ids of the three finding models by reason, rule key and absent-rate group (the
    # fixture has 22 unresolved-value findings, 1 pending owner rule finding, fund 1 c-31 R1d, and 2 absent-rate findings)
    reason_first = {m: _finding_ids(work / "ci.duckdb", m) for m in S5_FINDING_MODELS}
    check_first = {m: _finding_ids(work / "ci.duckdb", m) for m in S6_FINDING_MODELS}
    _run("dbt build (second build of the name and class findings)",
         [dbt, "build", "--select", "+int_text_name_finding", "+int_text_class_finding", "+int_text_class_constraint_finding",
          "+int_page_total_row_finding", "+int_block_finding", "+int_row_coverage_finding", "+int_industry_finding",
          *("+" + m for m in S5_FINDING_MODELS), *("+" + m for m in S6_FINDING_MODELS), "--exclude",
          "resource_type:test", "resource_type:unit_test", *common2], WAREHOUSE, env2)
    ids_second = _finding_ids(second / "ci.duckdb")
    if not ids_first or ids_first != ids_second:
        print(f"== finding ids differ across two builds: first {ids_first}, second {ids_second}", flush=True)
        sys.exit(1)
    print(f"== name finding ids identical across two builds: {len(ids_first)} ids", flush=True)
    class_second = _finding_ids(second / "ci.duckdb", "int_text_class_finding")
    if not class_first or class_first != class_second:
        print(f"== class finding ids differ across two builds: first {class_first}, second {class_second}", flush=True)
        sys.exit(1)
    print(f"== class finding ids identical across two builds: {len(class_first)} ids", flush=True)
    constraint_second = _finding_ids(second / "ci.duckdb", "int_text_class_constraint_finding")
    if not constraint_first or constraint_first != constraint_second:
        print(f"== class constraint finding ids differ across two builds: first {constraint_first}, second {constraint_second}", flush=True)
        sys.exit(1)
    print(f"== class constraint finding ids identical across two builds: {len(constraint_first)} ids", flush=True)
    total_row_second = _finding_ids(second / "ci.duckdb", "int_page_total_row_finding")
    if not total_row_first or total_row_first != total_row_second:
        print(f"== total row finding ids differ across two builds: first {total_row_first}, second {total_row_second}", flush=True)
        sys.exit(1)
    print(f"== total row finding ids identical across two builds: {len(total_row_first)} ids", flush=True)
    block_second = _finding_ids(second / "ci.duckdb", "int_block_finding")
    if not block_first or block_first != block_second:
        print(f"== block finding ids differ across two builds: first {block_first}, second {block_second}", flush=True)
        sys.exit(1)
    print(f"== block finding ids identical across two builds: {len(block_first)} ids", flush=True)
    coverage_second = _finding_ids(second / "ci.duckdb", "int_row_coverage_finding")
    if not coverage_first or coverage_first != coverage_second:
        print(f"== row coverage finding ids differ across two builds: first {coverage_first}, second {coverage_second}", flush=True)
        sys.exit(1)
    print(f"== row coverage finding ids identical across two builds: {len(coverage_first)} ids", flush=True)
    industry_second = _finding_ids(second / "ci.duckdb", "int_industry_finding")
    if not industry_first or industry_first != industry_second:
        print(f"== industry finding ids differ across two builds: first {industry_first}, second {industry_second}", flush=True)
        sys.exit(1)
    print(f"== industry finding ids identical across two builds: {len(industry_first)} ids", flush=True)
    for model in S5_FINDING_MODELS:
        second_ids = _finding_ids(second / "ci.duckdb", model)
        if not reason_first[model] or reason_first[model] != second_ids:
            print(f"== {model} ids differ across two builds: first {reason_first[model]}, second {second_ids}", flush=True)
            sys.exit(1)
        print(f"== {model} ids identical across two builds: {len(second_ids)} ids", flush=True)
    for model in S6_FINDING_MODELS:
        second_ids = _finding_ids(second / "ci.duckdb", model)
        if check_first[model] != second_ids:
            print(f"== {model} ids differ across two builds: first {check_first[model]}, second {second_ids}", flush=True)
            sys.exit(1)
        note = "" if second_ids else " (no fixture rows)"
        print(f"== {model} ids identical across two builds: {len(second_ids)} ids{note}", flush=True)
    # (f) slice 7 Part 2 Task 4: clearing facts. Every query of scripts/clearing/facts.py runs against the first build's database
    # with arguments that match nothing (facts.check_schema), so a model or column the clearing loop reads that is renamed or
    # dropped fails here. It checks that the columns exist, not what they mean.
    sys.path.insert(0, str(WAREHOUSE / "scripts"))
    from clearing import facts
    errors = facts.check_schema(work / "ci.duckdb")
    for error in errors:
        print(f"== clearing facts: {error}", flush=True)
    if errors:
        sys.exit(1)
    print(f"== clearing facts: {len(facts.queries())} queries run against the fixture database", flush=True)
    print("== fixture build passed", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main())
