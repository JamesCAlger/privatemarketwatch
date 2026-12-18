"""Slice 7 Task 7: explain every table that differs between the build before Part 1 and the full build after it. Read-only.

Kept in docs/ (not scripts/) because it names many models and is a one-off record, not an outside reader of them.
Usage: .venv\\Scripts\\python.exe docs\\slice7_before_after.py <before.duckdb> <after.duckdb>
For each table that differs (compare_builds rules: EXCEPT ALL both ways, shared columns only), it prints the columns whose
values changed (a column whose own values, as a multiset, differ) and the row counts.
Then the four required checks and the correction outcome counts. ASCII output only.
"""
import sys

import duckdb

# Columns that hold a correction id or an id hashed from one (Task 3 list). Their change is the re-key itself.
ID_COLUMNS = ("correction_id", "rule_id", "new_rule_id", "ir_rule_id", "row_correction_ids", "pk_correction_id",
              "it_correction_id", "ct_correction_id", "kind_correction_id")
OLD_ID, NEW_ID = "int_correction_not_applied_finding:22dcd69bc5bb534f", "int_correction_not_applied_finding:89d63707816651d9"


def cols(con, alias, table):
    q = ("select column_name from duckdb_columns() where database_name = ? and schema_name = 'main' and table_name = ? "
         "order by column_index")
    return [r[0] for r in con.execute(q, [alias, table]).fetchall()]


def diff(con, table, use):
    sel = ", ".join(f'"{c}"' for c in use)
    a, b = f'select {sel} from l.main."{table}"', f'select {sel} from r.main."{table}"'
    lo = con.execute(f"select count(*) from ({a} except all {b})").fetchone()[0]
    ro = con.execute(f"select count(*) from ({b} except all {a})").fetchone()[0]
    return lo, ro


def explain(con, table, shared):
    """Row counts that differ, then the columns whose own values (as a multiset) changed, then the rows that still
    differ when those columns are ignored (0 means they explain the whole difference)."""
    lo, ro = diff(con, table, shared)
    if not (lo or ro):
        return None
    changed = [c for c in shared if any(diff(con, table, [c]))]
    rest = [c for c in shared if c not in changed]
    after = diff(con, table, rest) if rest else (0, 0)
    return lo, ro, changed, after


def main(before, after):
    con = duckdb.connect()
    con.execute(f"attach '{before}' as l (read_only)")
    con.execute(f"attach '{after}' as r (read_only)")
    lt = {r[0] for r in con.execute("select table_name from duckdb_tables() where database_name='l' and schema_name='main'").fetchall()}
    rt = {r[0] for r in con.execute("select table_name from duckdb_tables() where database_name='r' and schema_name='main'").fetchall()}
    print("only in after:", sorted(rt - lt), flush=True)
    print("only in before (stale tables of earlier builds, if any):", sorted(lt - rt))
    print("== per table: rows differing (left_only/right_only), columns whose values changed")
    for t in sorted(lt & rt):
        lc, rc = cols(con, "l", t), cols(con, "r", t)
        shared = [c for c in lc if c in rc]
        note = ""
        if set(lc) != set(rc):
            note = " [columns differ: " + ",".join(sorted(set(lc) ^ set(rc))) + "; compared on the %d shared]" % len(shared)
        res = explain(con, t, shared)
        if res or note:
            n = con.execute(f'select count(*) from r.main."{t}"').fetchone()[0]
            if res:
                print(f"{t}: rows={n} left_only={res[0]} right_only={res[1]} changed_columns={res[2]} "
                      f"rows still differing with those ignored={res[3]}{note}", flush=True)
            else:
                print(f"{t}: rows={n} shared columns EQUAL (0/0){note}")
    print("== required check 1: int_observation_field, ignoring correction id columns")
    shared = [c for c in cols(con, "l", "int_observation_field") if c not in ID_COLUMNS]
    print("ignored:", [c for c in cols(con, "l", "int_observation_field") if c in ID_COLUMNS], "differing rows left/right:", diff(con, "int_observation_field", shared),
          "of", con.execute("select count(*) from r.main.int_observation_field").fetchone()[0])
    print("== required check 2: published values")
    for t in ("wh_fact_observation", "fact_observation", "fact_fund_period"):
        print(t, "all columns, differing rows left/right:", diff(con, t, cols(con, "l", t)))
    print("== required check 3: finding ids")
    for t in ("ledger_finding", "ledger_state", "ledger_queue"):
        lo = [r[0] for r in con.execute(f"select finding_id from l.main.{t} except select finding_id from r.main.{t}").fetchall()]
        ro = [r[0] for r in con.execute(f"select finding_id from r.main.{t} except select finding_id from l.main.{t}").fetchall()]
        n = con.execute(f"select count(*) from r.main.{t}").fetchone()[0]
        print(t, "rows", n, "only before:", lo, "only after:", ro, "as planned:", lo == [OLD_ID] and ro == [NEW_ID])
    print("== correction outcomes (int_correction_application, rows by outcome)")
    for side, name in (("l", "before"), ("r", "after")):
        rows = con.execute(f"select outcome, count(*) from {side}.main.int_correction_application group by 1 order by 1").fetchall()
        print(name, rows, "total", sum(n for _, n in rows))
    print("== required check 4: decisions")
    print("ledger_state rows with a deciding decision:", con.execute("select count(*) from r.main.ledger_state where deciding_decision_id is not null").fetchone()[0])
    print("ledger_state by state:", con.execute("select state, count(*) from r.main.ledger_state group by 1 order by 1").fetchall())
    print("ledger_orphan_decision rows:", con.execute("select count(*) from r.main.ledger_orphan_decision").fetchone()[0])
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1], sys.argv[2]))
