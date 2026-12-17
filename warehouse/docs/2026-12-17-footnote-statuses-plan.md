# Footnote Statuses Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Publish one checked field, `commitment_status`, for the five v0.5 funds, and stop 434 undrawn Ares revolvers failing the loan-terms checks.

**Architecture:** A page-layer model reads the Ares "nothing drawn" marker and feeds the existing `int_commitment_line`. A new model gives each published position its `commitment_status` and joins the observation tables. A second page-layer model reads the company names of each fund's commitments table, and a finding source compares the two in both directions.

**Tech Stack:** dbt on DuckDB (SQL, Jinja), Python 3.13 in `warehouse/.venv`, pytest.

**Spec:** `warehouse/docs/2026-12-17-footnote-statuses-spec.md` (approved by the owner 2026-12-17)

## Global Constraints

- Work in the `warehouse-dbt` worktree, branch `warehouse-footnote-statuses`. All paths below are relative to `warehouse/`.
- Selective dbt builds while working. ONE full build, in Task 6. Never two dbt builds at once.
- No paid model call. No SEC download. No write under the repository's `pipeline/` or `data/`.
- Do not stage `data/overrides/bdc_xbrl_wrappers/0001287750.json` or any untracked `.sql` file that was there before. Stage files by name.
- Never loosen the FORBIDDEN list of `pytests/test_text_models_no_production.py`.
- No fund names or CIKs in SQL models (`pytests/test_no_fund_names_in_sql.py`).
- No ceiling or pin is raised. If one fails, stop and report it.
- Existing finding ids do not change. Only K1 and N6 findings may clear.
- Do not run `scripts/text/f2_write_rulings.py`: it would drop a later ruling.
- Never run bare `python -` or an empty heredoc into Python: it hangs.
- Every query behind a reported count is kept in `scripts/footnote_statuses/` and run read-only:
  `.venv\Scripts\python.exe scripts\slice5\run_sql_db.py target\warehouse.duckdb <file> 60`
- Commits are local, with the session's attribution lines. A push or PR needs the owner's go.

## Files

| File | Task | Responsibility |
|---|---|---|
| `macros/footnote_cell_mark.sql` (new) | 1 | The one definition of a printed marker in a cell |
| `models/intermediate/checks/int_undrawn_note_line.sql` (new) | 1 | Rows whose own marker leads to a "nothing drawn" note; page layer only |
| `models/intermediate/checks/int_commitment_line.sql` | 1 | Takes both kinds of evidence |
| `macros/commitment_status.sql` (new) | 2 | The rule order of spec section 2 |
| `models/intermediate/footnotes/int_position_commitment_status.sql` (new) | 2 | One row per published position |
| `macros/commitment_company.sql` (new) | 3 | Table layouts and the company key |
| `models/intermediate/page/int_commitment_company.sql` (new) | 3 | Companies in the current-period commitments table |
| `models/intermediate/findings/int_commitment_table_detail.sql` (new) | 4 | The check, as a listing |
| `models/intermediate/findings/int_commitment_table_finding.sql` (new) | 5 | The ledger source |

---

### Task 1: The Ares check repair

**Files:**
- Create: `macros/footnote_cell_mark.sql`, `models/intermediate/checks/int_undrawn_note_line.sql`
- Modify: `models/intermediate/footnotes/int_footnote_mark.sql` (CTE `cell_mark`), `models/intermediate/checks/int_commitment_line.sql`, `models/intermediate/checks/_text_class.yml`, `seeds/footnote_status.csv`, `docs/f2_family_sheet.csv`, `docs/f2_family_rulings.csv`, `models/intermediate/findings/int_status_tag_only_detail.sql`
- Generated: `scripts/text/footnote_rules.json`, `wrappers/0001287750.json`

**Interfaces:**
- Produces: status code `undrawn`, always given together with `unfunded`.
- Produces: `int_undrawn_note_line(accession, context_id, rule_id)`.
- Produces: `int_commitment_line(accession, context_id, evidence, evidence_kind)`, `evidence_kind` in `heading`, `undrawn_note`; one row per position, `heading` wins.

- [ ] **Step 1: Record the state before**

Create `scripts/footnote_statuses/q_before_ids.sql`:

```sql
select finding_id, "check" from ledger_state where produced order by 1
```

Run it and save the output as `scripts/footnote_statuses/ledger_ids_before.tsv`. Expected: 410 rows.

- [ ] **Step 2: Write the failing unit test**

Add to `unit_tests:` in `models/intermediate/checks/_text_class.yml`:

```yaml
  - name: int_undrawn_note_line_cases
    description: >
      m1 prints marker (9) and note 9 says nothing was drawn: listed. FALSE POSITIVES: m2 prints (8), an unfunded note that does
      not say nothing was drawn; m3 prints no marker; m4 is not published; m5 prints (9) in a table whose own list gives 9 to
      another note. None is listed.
    model: int_undrawn_note_line
    given:
      - input: ref('int_page_position')
        format: sql
        rows: |
          select 'A' as accession, ctx as context_id, '1' as cik, date '2026-03-31' as report_date, pub as is_published
               , 'one_row' as placement_status, r as row_index, t as table_index
          from (values ('m1', true, 1, 1), ('m2', true, 2, 1), ('m3', true, 3, 1), ('m4', false, 4, 1), ('m5', true, 5, 2)) v(ctx, pub, r, t)
      - input: ref('int_page_cell_column')
        format: sql
        rows: |
          select 'A' as accession, r as row_index, 'h' as header_signature, s as shape, x as text
          from (values (1, 'footnote_mark', '(9)'), (2, 'text', 'Revolver (8)'), (3, 'text', 'Revolver'), (4, 'footnote_mark', '(9)')
                     , (5, 'footnote_mark', '(9)')) v(r, s, x)
      - input: ref('int_footnote_table_list')
        format: sql
        rows: |
          select 'A' as accession, t as table_index, l as list_seq from (values (1, 1), (2, 2)) v(t, l)
      - input: ref('int_footnote_printed')
        format: sql
        rows: |
          select 'A' as accession, l as list_seq, n as label, k as family_key
          from (values (1, 9, 'none_drawn'), (1, 8, 'portion'), (2, 9, 'other')) v(l, n, k)
      - input: ref('int_footnote_rule')
        format: sql
        rows: |
          select id as rule_id, '1' as cik, date '2022-01-01' as valid_from, null::date as valid_to, k as family_key, s as statuses
          from (values ('r1', 'none_drawn', ['undrawn', 'unfunded']), ('r2', 'portion', ['unfunded']), ('r3', 'other', []::varchar[])) v(id, k, s)
    expect:
      rows:
        - {context_id: m1, rule_id: r1}
```

- [ ] **Step 3: Run it and see it fail**

Run: `.\dbt.ps1 test --select "test_name:int_undrawn_note_line_cases"`
Expected: an error that model `int_undrawn_note_line` is not found.

- [ ] **Step 4: Move the marker read into a macro**

Create `macros/footnote_cell_mark.sql`:

```sql
{#- The printed footnote markers of every cell (text slice F task F1; one definition since the footnote statuses slice, 2026-12-17).
One row per cell that holds a marker: accession, row_index, header_signature, cell_place (own_cell, end_of_cell, inside_cell),
labels. Page layer only. Used by int_footnote_mark and int_undrawn_note_line. -#}
{% macro footnote_cell_mark(cell_column) -%}
select
    c.accession, c.row_index, c.header_signature
    , case when c.shape = 'footnote_mark' then 'own_cell'
           when regexp_matches(c.text, '\(\s*\d{1,3}\s*\)\s*$') then 'end_of_cell'
           else 'inside_cell' end as cell_place
    , regexp_extract_all(
        case when c.shape = 'footnote_mark' then c.text
             when regexp_matches(c.text, '\(\s*\d{1,3}\s*\)\s*$')
                 then regexp_extract(c.text, '((?:\s*\(\s*\d{1,3}\s*\))+)\s*$', 1)
             else c.text end
        , '\(\s*(\d{1,3})\s*\)', 1) as labels
from {{ cell_column }} c
where c.shape in ('footnote_mark', 'text') and regexp_matches(c.text, '\(\s*\d{1,3}\s*\)')
{%- endmacro %}
```

In `int_footnote_mark.sql`, replace the body of the `cell_mark` CTE:

```sql
, cell_mark as (
    {{ footnote_cell_mark(ref('int_page_cell_column')) }}
)
```

- [ ] **Step 5: Write the model**

Create `models/intermediate/checks/int_undrawn_note_line.sql`:

```sql
-- Footnote statuses slice (2026-12-17, owner ruling): one row per published position whose OWN printed row carries the marker of a
-- footnote that says nothing was drawn (status undrawn of the fund's footnote_status rule): (accession, context_id).
-- Page layer only: positions as read (int_page_position), never corrected ones, so the text checks may read it
-- (pytests/test_text_models_no_production.py). int_position_status gives the same status after corrections, for publishing.
-- A marker carried from the issuer's row is NOT used. Not evidence on its own: the checks also need a fair value not above zero.
with mark as (
    {{ footnote_cell_mark(ref('int_page_cell_column')) }}
)

, mark_label as (
    select m.accession, m.row_index, cast(u.label as integer) as label
    from mark m, unnest(m.labels) as u (label)
)

, undrawn_note as (
    select distinct f.accession, f.list_seq, f.label, r.rule_id, r.cik, r.valid_from, r.valid_to
    from {{ ref('int_footnote_printed') }} f
    join {{ ref('int_footnote_rule') }} r on r.family_key = f.family_key
    where list_contains(r.statuses, 'undrawn')
)

select p.accession, p.context_id, min(n.rule_id) as rule_id
from {{ ref('int_page_position') }} p
join mark_label m on m.accession = p.accession and m.row_index = p.row_index
join {{ ref('int_footnote_table_list') }} l on l.accession = p.accession and l.table_index = p.table_index
join undrawn_note n on n.accession = p.accession and n.list_seq = l.list_seq and n.label = m.label and n.cik = p.cik
where p.is_published and p.placement_status = 'one_row'
  and p.report_date >= n.valid_from and (n.valid_to is null or p.report_date <= n.valid_to)
group by p.accession, p.context_id
```

Register it in `_text_class.yml` after `int_commitment_line`:

```yaml
  - name: int_undrawn_note_line
    config:
      meta:
        kind: check
    description: >
      Footnote statuses slice, 2026-12-17. One row per published position whose own printed row carries the marker of a footnote
      that says nothing was drawn. Page layer only. Read by int_commitment_line.
    columns:
      - name: accession
        data_tests: [not_null]
      - name: context_id
        data_tests: [not_null]
      - name: rule_id
        data_tests: [not_null]
```

Run the Step 3 command. Expected: PASS.

- [ ] **Step 6: Add the status code and the ruling**

1. `seeds/footnote_status.csv`, after the `unfunded` row:
   `undrawn,Nothing drawn,flag,have had no amount funded by the fund,false,`
2. `docs/f2_family_sheet.csv`: add columns `undrawn_proposed,undrawn_fwd,undrawn_rev` after `unfunded_rev`, blank on every row. On item `F87750-1acb3d6dd5`, set `owner_ruling` to `statuses=undrawn+unfunded; about=position`. Edit with Python's `csv` module in a named script file, and keep the file's line endings.
3. `docs/f2_family_rulings.csv`: on the same item, set the ruling to the same text and the source to `owner 2026-12-17, live session: nothing drawn under this note; one field with undrawn, partly_drawn, unclear`.
4. `int_status_tag_only_detail.sql`: add as the last line, so the same rows are not listed twice:
   `where t.status_code <> 'undrawn'  -- always given together with unfunded, which lists the same rows`
5. Regenerate, then load:

```powershell
.venv\Scripts\python.exe scripts\text\f2_draft_footnote_rules.py
.venv\Scripts\python.exe scripts\text\footnote_rules_to_wrappers.py
.\load_readings.ps1
.venv\Scripts\python.exe -m pytest pytests\test_footnote_rules.py -q
```

Expected: 317 rules, as before; `wrappers/0001287750.json` is the only wrapper changed, in one entry; pytest passes. `git diff --stat` shows no whole-file change; if it does, the line endings moved: fix them before going on.

- [ ] **Step 7: Take both kinds of evidence in `int_commitment_line`**

Replace its query, and correct its header, which says the footnote status is not used:

```sql
with heading as (
    select accession, context_id, arg_min(text, heading_rank) as evidence
    from {{ ref('int_position_heading') }}
    where regexp_matches(lower(text), '{{ var("commitment_heading_pattern") }}')
    group by accession, context_id
)

select accession, context_id, evidence, 'heading' as evidence_kind from heading
union all
select n.accession, n.context_id, n.rule_id, 'undrawn_note'
from {{ ref('int_undrawn_note_line') }} n
anti join heading h on h.accession = n.accession and h.context_id = n.context_id
```

In `_text_class.yml`, give `int_commitment_line` a column `evidence_kind` with `not_null` and `accepted_values` (`heading`, `undrawn_note`), and correct its description the same way. The macro `commitment_line_passes` does not change; cases a2 and a3 of `tests/commitment_line_cases.sql` already prove that a real break still fails.

- [ ] **Step 8: Build and measure**

```powershell
.\dbt.ps1 seed --select footnote_status
.\dbt.ps1 build --select int_footnote_rule+ int_footnote_mark+ int_undrawn_note_line+
.venv\Scripts\python.exe -m pytest pytests\test_text_models_no_production.py -q
```

Create `scripts/footnote_statuses/q_task1_checks.sql`:

```sql
select 'lines' as what, evidence_kind as detail, count(*) as n from int_commitment_line group by all
union all
select 'K1 ' || result, coalesce(reason, ''), count(*) from int_text_class_constraint
where constraint_name = 'K1' and cik = '0001287750' group by all
union all
select 'N6 ' || result, coalesce(reason, ''), count(*) from int_text_name_constraint
where constraint_name = 'N6_debt_instrument_facts' and cik = '0001287750' group by all
order by 1, 2
```

Expected:
- lines: 2,271 `heading` and 438 `undrawn_note`.
- Ares K1: 434 pass as `commitment_line`; 8 still fail (1 + 7; 442 before).
- Ares N6: 434 pass as `commitment_line`; 14 still fail (7 + 7; 448 before).
- Ledger ids against Step 1: none added; every id gone belongs to K1 or N6. None gone is possible, where a finding keeps other rows.

Any other result: stop and report.

- [ ] **Step 9: Commit**

```bash
git commit -m "warehouse: undrawn revolvers marked by footnote pass the loan-terms checks" -m "- New status undrawn (one wording rule); the marker is read from the printed page only.
- K1 and N6 pass such a row when its fair value is not above zero; the condition is unchanged."
```

---

### Task 2: The `commitment_status` field

**Files:**
- Create: `macros/commitment_status.sql`, `tests/commitment_status_cases.sql`, `tests/int_position_commitment_status_grid.sql`, `models/intermediate/footnotes/int_position_commitment_status.sql`
- Modify: `models/intermediate/footnotes/_footnote.yml`, `seeds/footnote_status_default.csv`, `seeds/observation_status.csv`, `macros/observation.sql`, `models/observation/int_observation_field.sql`, `models/observation/_observation.yml`, `models/marts_warehouse/wh_fact_observation.sql`, `models/marts_warehouse/_marts_warehouse.yml`, `tests/int_observation_field_sources_covered.sql`

**Interfaces:**
- Consumes: `int_position_status` codes `undrawn` and `unfunded`; `int_commitment_line.evidence_kind`.
- Produces: `int_position_commitment_status(accession, context_id, cik, report_date, commitment_status, status, basis, is_stated, rule_id, grade)`, one row per published position. `commitment_status` is null and `status` is `no_marker` where nothing marks the row.
- Produces: field `commitment_status` (text) in `int_observation_field`, `int_observation` and `wh_fact_observation`.

- [ ] **Step 1: Write the failing test**

Create `tests/commitment_status_cases.sql`:

```sql
-- Footnote statuses slice (spec section 2): macro commitment_status_basis on invented rows. Returns the cases that come out wrong.
--   c1 the note says nothing was drawn, fair value 0                        -> note_says_undrawn
--   c2 the same note, positive fair value and cost: the two disagree        -> marker_extent_not_shown (NOT partly drawn)
--   c3 printed under a commitments heading, negative fair value, no marker  -> commitment_heading
--   c4 under the heading, positive fair value, no marker                    -> null (the heading alone is not enough)
--   c5 marker, cost and fair value above zero                               -> marker_and_positive_value
--   c6 marker, negative cost and fair value (fees)                          -> marker_extent_not_shown
--   c7 marker, cost unknown                                                 -> marker_extent_not_shown
--   c8 FALSE POSITIVE: negative value, no marker, no heading                -> null
--   c9 marker, positive cost, fair value 0                                  -> marker_extent_not_shown
with cases as (
    select * from (values
          ('c1', true, false, true, 0.0, 0.0, 'note_says_undrawn')
        , ('c2', true, false, true, 5.0, 5.0, 'marker_extent_not_shown')
        , ('c3', false, true, false, null, -1.0, 'commitment_heading')
        , ('c4', false, true, false, 5.0, 5.0, null)
        , ('c5', false, false, true, 5.0, 5.0, 'marker_and_positive_value')
        , ('c6', false, false, true, -1.0, -1.0, 'marker_extent_not_shown')
        , ('c7', false, false, true, null, 5.0, 'marker_extent_not_shown')
        , ('c8', false, false, false, -1.0, -1.0, null)
        , ('c9', false, false, true, 5.0, 0.0, 'marker_extent_not_shown')
    ) t(case_id, says_undrawn, under_heading, is_marked, cost, fair_value, expected)
)
select case_id, expected, got
from (
    select case_id, expected
        , {{ commitment_status_basis('says_undrawn', 'under_heading', 'is_marked', 'cost', 'fair_value') }} as got
    from cases
)
where got is distinct from expected
```

- [ ] **Step 2: Run it and see it fail**

Run: `.\dbt.ps1 test --select commitment_status_cases`
Expected: a compilation error, `commitment_status_basis` is undefined.

- [ ] **Step 3: Write the macros**

Create `macros/commitment_status.sql`:

```sql
{#- Footnote statuses slice, spec section 2 (owner 2026-12-17): why a position has a commitment status; first match wins, null is no
marker. marker_and_positive_value is an INFERENCE: only fees are booked on an undrawn line, so a positive cost means something was
drawn. A row whose note says nothing was drawn and whose fair value is positive is not resolved here: it is unclear, and is listed
by int_commitment_table_detail. -#}
{% macro commitment_status_basis(says_undrawn, under_heading, is_marked, cost, fair_value) -%}
case
    when {{ says_undrawn }} and {{ fair_value }} <= 0 then 'note_says_undrawn'
    when {{ under_heading }} and {{ fair_value }} <= 0 then 'commitment_heading'
    when {{ is_marked }} and not {{ says_undrawn }} and {{ cost }} > 0 and {{ fair_value }} > 0 then 'marker_and_positive_value'
    when {{ is_marked }} then 'marker_extent_not_shown'
end
{%- endmacro %}

{#- The published value of a basis. -#}
{% macro commitment_status_value(basis) -%}
case {{ basis }}
    when 'note_says_undrawn' then 'undrawn'
    when 'commitment_heading' then 'undrawn'
    when 'marker_and_positive_value' then 'partly_drawn'
    when 'marker_extent_not_shown' then 'unclear'
end
{%- endmacro %}
```

Run the Step 2 command. Expected: PASS.

- [ ] **Step 4: Write the model**

Add to `seeds/footnote_status_default.csv` (its one reader, `int_position_nonaccrual`, filters on `nonaccrual`, so it is not affected):

```csv
gd_commitment_heading,unfunded,undrawn,"Footnote statuses slice (owner 2026-12-17): a position printed under a commitments heading with a fair value not above zero is undrawn. Names the rule of int_position_commitment_status, so that the value names a rule. No fund appears here."
```

Create `models/intermediate/footnotes/int_position_commitment_status.sql`:

```sql
-- Footnote statuses slice (2026-12-17; spec section 2): one row per published position (int_row_corrected is_published).
-- commitment_status describes the ROW, not the whole loan:
--   undrawn       nothing is drawn on this row
--   partly_drawn  some is drawn and some is not (inferred from a marker with cost and fair value above zero)
--   unclear       marked as unfunded or partly unfunded; the filing does not show how much
--   null          no marker (status no_marker). NOT the same as fully drawn.
-- basis: macro commitment_status_basis. is_stated: the filing's words or heading say it; false where it is inferred or not shown.
-- Cost and fair value are the final ones (int_field_classed), as int_observation holds them.
with position as (
    select accession, context_id, cik, report_date from {{ ref('int_row_corrected') }} where is_published
)

, amount as (
    select accession, context_id
        , max(value) filter (where field = 'cost') as cost
        , max(value) filter (where field = 'fair_value') as fair_value
    from {{ ref('int_field_classed') }}
    where field in ('cost', 'fair_value')
    group by 1, 2
)

, marker as (
    select accession, context_id
        , bool_or(status_code = 'undrawn') as says_undrawn
        , array_to_string(list_sort(list_distinct(flatten(list(rule_ids)))), ';') as rule_id
        , case when bool_and(grade = 'checked') then 'checked' else 'untested' end as grade
    from {{ ref('int_position_status') }}
    where status_code in ('undrawn', 'unfunded')
    group by 1, 2
)

, heading as (
    select accession, context_id from {{ ref('int_commitment_line') }} where evidence_kind = 'heading'
)

, joined as (
    select
        p.accession, p.context_id, p.cik, p.report_date
        , a.cost, a.fair_value
        , coalesce(m.says_undrawn, false) as says_undrawn
        , m.context_id is not null as is_marked
        , h.context_id is not null as under_heading
        , m.rule_id as marker_rule_id
        , m.grade as marker_grade
    from position p
    left join amount a on a.accession = p.accession and a.context_id = p.context_id
    left join marker m on m.accession = p.accession and m.context_id = p.context_id
    left join heading h on h.accession = p.accession and h.context_id = p.context_id
)

, based as (
    select *, {{ commitment_status_basis('says_undrawn', 'under_heading', 'is_marked', 'cost', 'fair_value') }} as basis
    from joined
)

select
    accession
    , context_id
    , cik
    , report_date
    , {{ commitment_status_value('basis') }} as commitment_status
    , coalesce({{ commitment_status_value('basis') }}, 'no_marker') as status
    , basis
    , basis in ('note_says_undrawn', 'commitment_heading') as is_stated
    , case when basis = 'commitment_heading' then 'gd_commitment_heading' when basis is not null then marker_rule_id end as rule_id
    , case when basis = 'commitment_heading' then 'untested' when basis is not null then marker_grade end as grade
from based
```

Register it in `_footnote.yml`:

```yaml
  - name: int_position_commitment_status
    config:
      meta:
        kind: pipeline
    description: >
      Footnote statuses slice, 2026-12-17. One row per published position: whether the filing marks it as an unfunded commitment, and
      how much is drawn (undrawn, partly_drawn, unclear). No marker is null with status no_marker, which does not mean fully drawn.
    columns:
      - name: accession
        data_tests: [not_null]
      - name: context_id
        data_tests: [not_null]
      - name: status
        data_tests:
          - not_null
          - accepted_values:
              arguments:
                values: ['undrawn', 'partly_drawn', 'unclear', 'no_marker']
```

Create `tests/int_position_commitment_status_grid.sql`:

```sql
-- One row per published position and no other. Returns the offenders.
select accession, context_id, count(s) as status_rows, count(p) as position_rows
from (
    select accession, context_id, 1 as s, null::integer as p from {{ ref('int_position_commitment_status') }}
    union all
    select accession, context_id, null::integer, 1 from {{ ref('int_row_corrected') }} where is_published
)
group by 1, 2
having count(s) <> 1 or count(p) <> 1
```

- [ ] **Step 5: Wire it into the observation tables**

1. `macros/observation.sql`, after the `non_qualifying` entry:
   `{'field': 'commitment_status', 'source_model': 'int_position_commitment_status', 'value_type': 'text'},`
2. `seeds/observation_status.csv`, five rows:

```csv
int_position_commitment_status,undrawn,has_value,nothing is drawn on this row
int_position_commitment_status,partly_drawn,has_value,some is drawn and some is not
int_position_commitment_status,unclear,has_value,marked as unfunded and the filing does not show how much (a value by the owner's approval of the spec 2026-12-17)
int_position_commitment_status,no_marker,absent,no unfunded marker or commitments heading on the row; not the same as fully drawn
int_position_commitment_status,no_source_row,absent,the source has no row for the position
```

3. `int_observation_field.sql`: one header line for the field, and a last branch of `source_row`:

```sql
    union all
    select
        accession, context_id, 'commitment_status', commitment_status, null::double, null::date, status, basis, rule_id
        , null::varchar, grade
    from {{ ref('int_position_commitment_status') }}
```

4. `tests/int_observation_field_sources_covered.sql`, a branch of `source_field`:
   `union all select 'int_position_commitment_status', 'commitment_status'`
5. `wh_fact_observation.sql`: add `, commitment_status` after `, non_qualifying`. Name it in `_marts_warehouse.yml`, and say that blank does not mean fully drawn.
6. `_observation.yml`: every unit test of `int_observation_field` needs the new input. Give each one an empty relation:

```yaml
      - input: ref('int_position_commitment_status')
        format: sql
        rows: |
          select null::varchar as accession, null::varchar as context_id, null::varchar as commitment_status, null::varchar as status
               , null::varchar as basis, null::varchar as rule_id, null::varchar as grade where false
```

- [ ] **Step 6: Build and measure**

```powershell
.\dbt.ps1 seed --select footnote_status_default observation_status
.\dbt.ps1 build --select int_position_commitment_status+
```

Create `scripts/footnote_statuses/q_task2_counts.sql`:

```sql
select s.cik, s.basis, s.commitment_status, count(*) as n, round(sum(o.fair_value) / 1e6, 1) as fair_value_m
from int_position_commitment_status s
join int_observation o on o.accession = s.accession and o.context_id = s.context_id
where s.basis is not null
group by all order by 1, 2
```

Expected:

| Fund | undrawn | partly_drawn | unclear |
|---|---:|---:|---:|
| Ares | 436 | 0 | 2 |
| BCRED | 0 | 3,801 | 0 |
| Blue Owl | 2,271 (all by heading) | 1,421 | 794 |
| Apollo | 0 | 1,312 | 1,382 |
| HPS | 0 | 857 | 1,481 |

`int_observation` keeps 63,784 rows, and 1,492 of them have a non-empty `fields_unresolved`. Any other result: stop and report.

- [ ] **Step 7: Commit**

```bash
git commit -m "warehouse: commitment_status on every published position" -m "- undrawn, partly_drawn, unclear, or blank for no marker; basis and rule id carried.
- partly_drawn is inferred from a marker with cost and fair value above zero."
```

---

### Task 3: The companies in the fund's commitments table

**Files:**
- Create: `macros/commitment_company.sql`, `tests/commitment_company_cases.sql`, `models/intermediate/page/int_commitment_company.sql`
- Modify: `models/intermediate/page/_page.yml`, `dbt_project.yml` (one var)

**Interfaces:**
- Produces: macros `commitment_table_layout(header)`, `commitment_company_key(expr)`, `commitment_company_row(layout, cells)`.
- Produces: `int_commitment_company(accession, cik, report_date, company_key, company_text, layout, first_row_index)`, one row per filing and company of the current-period table.

- [ ] **Step 1: Write the failing test**

Create `tests/commitment_company_cases.sql`:

```sql
-- Footnote statuses slice (spec section 3): the header layouts, the company key and the rows taken. Returns what comes out wrong.
-- r5 is the older layout with a dash for this period: the company has only a prior-period amount, so it is not taken.
with layout_case as (
    select * from (values
          ('h1', 'Investments | Commitment Type | Commitment Expiration Date | Unfunded Commitment | Fair Value', 'by_facility')
        , ('h2', '(in millions) Portfolio Company | Total revolving and delayed draw loan commitments | Less: funded commitments', 'by_company')
        , ('h3', 'Company | Total equity commitments | Less: funded equity commitments', 'by_company')
        , ('h4', 'Portfolio Company | Investment | June 30, 2024 | December 31, 2023', 'two_dates')
        , ('h5', 'Commitments and contingencies (Note 7)', null)
        , ('h6', 'Total Unfunded Commitments | 9,571,446 | (51,923)', null)
    ) t(case_id, header, expected)
)

, key_case as (
    select * from (values
          ('k1', 'AI Titan Parent, Inc. (dba Prometheus Group)', 'ai titan parent inc')
        , ('k2', 'Aardvark Bidco Pty LTD*', 'aardvark bidco pty ltd')
        , ('k3', 'Conair Holdings LLC(3)(8)', 'conair holdings llc')
        , ('k4', 'TIH Insurance Holdings, LLC.', 'tih insurance holdings llc')
    ) t(case_id, name, expected)
)

, row_case as (
    select * from (values
          ('r1', 'by_facility', ['Accordion Partners, LLC', 'Revolver', '9,612'], true)
        , ('r2', 'by_facility', ['Total Unfunded Commitments', '9,571,446'], false)
        , ('r3', 'by_facility', ['First Lien Debt'], false)
        , ('r4', 'two_dates', ['Bamboo US BidCo LLC', 'Revolving loan', '20,128', '-'], true)
        , ('r5', 'two_dates', ['Crewline Buyer, Inc.', 'Revolving loan', '-', '17,226'], false)
        , ('r6', 'two_dates', ['($ in thousands)', 'x', '1'], false)
    ) t(case_id, layout, cells, expected)
)

select case_id, expected, {{ commitment_table_layout('header') }} as got from layout_case
where {{ commitment_table_layout('header') }} is distinct from expected
union all
select case_id, expected, {{ commitment_company_key('name') }} from key_case
where {{ commitment_company_key('name') }} is distinct from expected
union all
select case_id, cast(expected as varchar), cast({{ commitment_company_row('layout', 'cells') }} as varchar) from row_case
where {{ commitment_company_row('layout', 'cells') }} is distinct from expected
```

Run: `.\dbt.ps1 test --select commitment_company_cases`
Expected: a compilation error, `commitment_table_layout` is undefined.

- [ ] **Step 2: Write the macros**

Create `macros/commitment_company.sql`:

```sql
{#- Footnote statuses slice, spec section 3. The header layouts of the funds' commitments tables, from a header row's cells joined by
' | '. Null: not a commitments table. two_dates is the older layout: one amount column for this period, one for the prior one. -#}
{% macro commitment_table_layout(header) -%}
case
    when regexp_matches({{ header }}, '(?i)commitment type.*commitment') then 'by_facility'
    when regexp_matches({{ header }}, '(?i)less: funded (equity )?commitments') then 'by_company'
    when regexp_matches({{ header }}, '(?i)^portfolio company \| investment \| [a-z]+ \d+, \d{4} \| [a-z]+ \d+, \d{4}') then 'two_dates'
end
{%- endmacro %}

{#- The key a company name is compared by: lower case; bracketed parts (dba, fka, footnote numbers) and asterisks dropped; punctuation
to spaces. Legal words are KEPT: dropping them would join two companies of one family. -#}
{% macro commitment_company_key(expr) -%}
nullif(trim(regexp_replace(regexp_replace(lower({{ expr }}), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '')
{%- endmacro %}

{#- Is this row a company of the CURRENT period? cells: the row's non-empty cells without currency signs. A row with one cell is a
heading; totals, bracketed captions and deductions are not companies; in two_dates the first amount must hold a digit (a dash means
the company has only a prior-period amount). -#}
{% macro commitment_company_row(layout, cells) -%}
coalesce(
    len({{ cells }}) >= 2
    and not regexp_matches(lower({{ cells }}[1]), '^(total|less|\()')
    and length({{ commitment_company_key(cells ~ '[1]') }}) > 2
    and ({{ layout }} <> 'two_dates' or regexp_matches({{ cells }}[3], '\d'))
    , false)
{%- endmacro %}
```

Run the test again. Expected: PASS.

- [ ] **Step 3: Write the model**

Add to `dbt_project.yml` under `vars`:

```yaml
  # commitment_table_gap (footnote statuses slice, 2026-12-17; int_commitment_company): commitments tables of one filing further apart
  #   than this many tables are separate runs. The first run is the current period; later runs reprint the prior period or belong to a
  #   joint venture. A trial of this rule gave names for all 77 filings.
  commitment_table_gap: 5
```

Create `models/intermediate/page/int_commitment_company.sql`:

```sql
-- Footnote statuses slice (2026-12-17; spec section 3): the companies in each filing's own commitments table, current period only. One
-- row per (accession, company_key). NAMES ONLY: no amount is read (a later slice).
-- A filing prints the table more than once (current period, prior period, joint ventures). Taken: the first run of commitments tables,
-- a run being tables at most var commitment_table_gap apart. Limit: a filing that printed the prior period first would be read wrong.
-- A company here has a commitment; that does not say which of its positions is the undrawn one.
with line as (
    select accession, table_index, row_index
        , list_filter(list_transform(cells, x -> trim(x)), x -> x not in ('', '$')) as cells
    from {{ ref('stg_filed_document_row') }}
    where table_index is not null
)

, headed as (
    select accession, table_index, row_index
        , {{ commitment_table_layout("array_to_string(cells, ' | ')") }} as layout
    from line
)

, table_found as (
    select accession, table_index, min(row_index) as header_row, arg_min(layout, row_index) as layout
    from headed
    where layout is not null
    group by 1, 2
)

, stepped as (
    select *, table_index - lag(table_index) over (partition by accession order by table_index) as step
    from table_found
)

, run as (
    select *, sum(case when step > {{ var('commitment_table_gap') }} then 1 else 0 end)
        over (partition by accession order by table_index) as run_no
    from stepped
)

, company as (
    select l.accession, l.row_index, r.layout, l.cells[1] as company_text, {{ commitment_company_key('l.cells[1]') }} as company_key
    from line l
    join run r on r.accession = l.accession and r.table_index = l.table_index
    where r.run_no = 0 and l.row_index > r.header_row and {{ commitment_company_row('r.layout', 'l.cells') }}
)

select
    c.accession
    , any_value(f.cik) as cik
    , any_value(f.document_period_end_date) as report_date
    , c.company_key
    , arg_min(c.company_text, c.row_index) as company_text
    , arg_min(c.layout, c.row_index) as layout
    , min(c.row_index) as first_row_index
from company c
join {{ ref('stg_filed_filing') }} f on f.accession = c.accession
group by c.accession, c.company_key
```

Register it in `_page.yml`:

```yaml
  - name: int_commitment_company
    config:
      meta:
        kind: pipeline
    description: >
      Footnote statuses slice, 2026-12-17. The companies in each filing's own commitments table, current period only. Names only; no
      amount is read. A company here has a commitment, which does not say which of its positions is undrawn.
    columns:
      - name: accession
        data_tests: [not_null]
      - name: company_key
        data_tests: [not_null]
      - name: layout
        data_tests:
          - accepted_values:
              arguments:
                values: ['by_facility', 'by_company', 'two_dates']
```

- [ ] **Step 4: Build and measure**

Run: `.\dbt.ps1 build --select int_commitment_company`

Create `scripts/footnote_statuses/q_task3_names.sql`:

```sql
select cik, count(distinct accession) as filings, count(*) as companies
    , count(distinct accession) filter (where layout = 'two_dates') as old_layout_filings
from int_commitment_company group by 1 order by 1
```

Expected filings: Ares 17, BCRED 16 or 17 (the filed layer holds one more BCRED filing than is published), Blue Owl 15 (7 in the old layout), Apollo 15, HPS 14. A trial of the same rules on 2026-12-17 gave 15,833 names in all; a large difference needs a cause.

- [ ] **Step 5: Commit**

```bash
git commit -m "warehouse: read the companies in each fund's commitments table" -m "- Names only, current period only, three header layouts, all 77 filings."
```

---

### Task 4: The check, measured before it enters the ledger

**Files:**
- Create: `models/intermediate/findings/int_commitment_table_detail.sql`
- Modify: `models/intermediate/findings/_check_findings.yml`, `seeds/check_group.csv`

**Interfaces:**
- Consumes: `int_position_commitment_status`, `int_commitment_company`, `commitment_company_key`, `int_position_status`, `int_observation`.
- Produces: `int_commitment_table_detail(accession, context_id, cik, report_date, group_id, company_key, fair_value, example)`; `group_id` in `marked_not_in_table`, `in_table_not_marked`, `undrawn_note_positive_value`.

- [ ] **Step 1: Write the failing unit test**

Add to `unit_tests:` in `_check_findings.yml`:

```yaml
  - name: int_commitment_table_detail_cases
    description: >
      b1 is partly drawn and its company is not in the table: marked_not_in_table. Beta is in the table and neither of its two
      positions is marked: both listed, in_table_not_marked. FALSE POSITIVES: Acme is in the table and a1 is marked, so a2 of the same
      company is not listed; g1 has only the issuer commitment note, so its company counts as marked; z1 is unmarked and not in the
      table. n1's note says nothing was drawn and its fair value is positive: undrawn_note_positive_value.
    model: int_commitment_table_detail
    given:
      - input: ref('int_position_commitment_status')
        format: sql
        rows: |
          select 'A' as accession, ctx as context_id, '1' as cik, date '2026-03-31' as report_date, v as commitment_status
          from (values ('a1', 'partly_drawn'), ('a2', null), ('b1', 'partly_drawn'), ('c1', null), ('c2', null), ('g1', null)
                     , ('z1', null), ('n1', 'unclear')) t(ctx, v)
      - input: ref('int_observation')
        format: sql
        rows: |
          select 'A' as accession, ctx as context_id, i as issuer, 'Loan' as instrument_text, fv as fair_value
          from (values ('a1', 'Acme, Inc.', 5.0), ('a2', 'Acme, Inc.', 6.0), ('b1', 'Bolt LLC', 7.0), ('c1', 'Beta Corp', 8.0)
                     , ('c2', 'Beta Corp', 9.0), ('g1', 'Gamma LP', 1.0), ('z1', 'Zeta', 2.0), ('n1', 'Nu Co', 3.0)) t(ctx, i, fv)
      - input: ref('int_position_status')
        format: sql
        rows: |
          select 'A' as accession, ctx as context_id, s as status_code
          from (values ('a1', 'unfunded'), ('b1', 'unfunded'), ('g1', 'issuer_commitment'), ('n1', 'unfunded'), ('n1', 'undrawn')) t(ctx, s)
      - input: ref('int_commitment_company')
        format: sql
        rows: |
          select 'A' as accession, k as company_key from (values ('acme inc'), ('beta corp'), ('gamma lp'), ('nu co')) t(k)
    expect:
      rows:
        - {context_id: b1, group_id: marked_not_in_table, fair_value: 7.0}
        - {context_id: c1, group_id: in_table_not_marked, fair_value: 8.0}
        - {context_id: c2, group_id: in_table_not_marked, fair_value: 9.0}
        - {context_id: n1, group_id: undrawn_note_positive_value, fair_value: 3.0}
```

Run: `.\dbt.ps1 test --select "test_name:int_commitment_table_detail_cases"`
Expected: model not found.

- [ ] **Step 2: Write the model**

Create `models/intermediate/findings/int_commitment_table_detail.sql`:

```sql
-- Footnote statuses slice (2026-12-17; spec section 3): the published positions whose commitment marks and the fund's own commitments
-- table disagree, by company name. One row per position and group.
--   marked_not_in_table          the position has a commitment status and the table does not list its company
--   in_table_not_marked          the table lists the company and none of its published positions is marked (a commitment status, or the
--                                issuer commitment note, which is used here only and never published)
--   undrawn_note_positive_value  the note says nothing was drawn and the fair value is above zero
-- A name spelled two ways reads as a disagreement. Agreement shows the company has a commitment, not that this row is the one.
with code as (
    select accession, context_id
        , bool_or(status_code = 'issuer_commitment') as has_issuer_note
        , bool_or(status_code = 'undrawn') as says_undrawn
    from {{ ref('int_position_status') }}
    group by 1, 2
)

, position as (
    select s.accession, s.context_id, s.cik, s.report_date, s.commitment_status, o.fair_value, o.issuer, o.instrument_text
        , {{ commitment_company_key('o.issuer') }} as company_key
        , coalesce(c.has_issuer_note, false) as has_issuer_note
        , coalesce(c.says_undrawn, false) as says_undrawn
    from {{ ref('int_position_commitment_status') }} s
    join {{ ref('int_observation') }} o on o.accession = s.accession and o.context_id = s.context_id
    left join code c on c.accession = s.accession and c.context_id = s.context_id
)

, judged as (
    select p.*
        , l.company_key is not null as in_table
        , bool_or(p.commitment_status is not null or p.has_issuer_note) over (partition by p.accession, p.company_key) as company_marked
    from position p
    left join {{ ref('int_commitment_company') }} l on l.accession = p.accession and l.company_key = p.company_key
)

, grouped as (
    select *, 'marked_not_in_table' as group_id from judged where commitment_status is not null and not in_table
    union all
    select *, 'in_table_not_marked' from judged where in_table and not company_marked
    union all
    select *, 'undrawn_note_positive_value' from judged where says_undrawn and fair_value > 0
)

select
    accession
    , context_id
    , cik
    , report_date
    , group_id
    , company_key
    , fair_value
    , group_id || ' | ' || coalesce(issuer, '') || ' | ' || coalesce(instrument_text, '') || ' | ' || accession || ' ' || context_id
        as example
from grouped
```

Register it in `_check_findings.yml`:

```yaml
  - name: int_commitment_table_detail
    config:
      meta:
        kind: finding_detail
    description: >
      Footnote statuses slice, 2026-12-17. Published positions whose commitment marks and the fund's own commitments table disagree, by
      company name, in both directions; and rows whose note says nothing was drawn with a fair value above zero.
    columns:
      - name: group_id
        data_tests:
          - accepted_values:
              arguments:
                values: ['marked_not_in_table', 'in_table_not_marked', 'undrawn_note_positive_value']
```

Add to `seeds/check_group.csv`:

```csv
commitment_table,marked_not_in_table,1,disposable_citation,"footnote statuses spec section 3 (owner 2026-12-17)","A position carries a commitment status and the fund's commitments table does not list its company."
commitment_table,in_table_not_marked,1,disposable_citation,"footnote statuses spec section 3 (owner 2026-12-17)","The fund's commitments table lists a company and none of its published positions is marked."
commitment_table,undrawn_note_positive_value,1,disposable_citation,"footnote statuses spec section 2 (owner 2026-12-17)","The footnote says nothing was drawn and the position's fair value is above zero."
```

Run the unit test. Expected: PASS.

- [ ] **Step 3: Measure**

```powershell
.\dbt.ps1 seed --select check_group
.\dbt.ps1 build --select int_commitment_table_detail
```

Create `scripts/footnote_statuses/q_task4_sides.sql`:

```sql
select cik, group_id, count(*) as positions, count(distinct accession || '|' || company_key) as company_filings
    , count(distinct report_date) as findings, round(sum(fair_value) / 1e6, 1) as fair_value_all_m
from int_commitment_table_detail group by 1, 2 order by 2, 1
```

Trial figures of 2026-12-17, to compare with:

| Fund | Marked positions not matched | Listed companies with no mark |
|---|---:|---:|
| Ares | 3 | 80 |
| BCRED | 28 | 24 |
| Blue Owl | 23, plus its 2,271 heading rows (not in the trial) | 5 |
| Apollo | 52 | 168 |
| HPS | 7 | 3 |

`undrawn_note_positive_value`: 2 (Ares). The trial also dropped an unclosed "(dba ..." tail from names, so a few more misses are possible.

Read 10 rows of each of the first two groups against the filing's own cells (`stg_filed_document_row`) and note the cause of each: a spelling difference, a read defect, or a real disagreement. Say that an agent read them, not a person.

- [ ] **Step 4: Commit, then STOP for the owner**

```bash
git commit -m "warehouse: commitment marks against the fund's commitments table, as a listing" -m "- Both directions by company name; not in the ledger until the owner has seen the counts."
```

**Owner checkpoint:** the counts per fund and side, how many findings they would add, and what the rows read were. Spec section 3: a side that is mostly noise stays a listing. Do not start Task 5 without the ruling.

---

### Task 5: The finding enters the ledger

Build only the groups the owner kept. If one is dropped, remove its `union all` branch, its `check_group` row and its unit test rows, and keep its query in `scripts/footnote_statuses/`.

**Files:**
- Create: `models/intermediate/findings/int_commitment_table_finding.sql`
- Modify: `macros/check_draft.sql`, `macros/ledger.sql`, `models/intermediate/findings/_check_findings.yml`, `ledger/README.md`, `ci/run_fixture_build.py`, `tests/ci_fixture_expected_ledger.sql`, `tests/ci_fixture_expected_footnotes.sql`

**Interfaces:**
- Consumes: `int_commitment_table_detail`, macro `check_draft_finding`.
- Produces: ledger source `int_commitment_table_finding`, one finding per fund, report date and group.

- [ ] **Step 1: Register the check**

`macros/check_draft.sql`, in `check_draft_sources`:

```
  {'check': 'commitment_table', 'keys': ['report_date', 'group_id'], 'fund_level': false},
```

`macros/ledger.sql`, in `ledger_finding_sources`, after `int_status_tag_only_finding`:

```
  {'check': 'int_commitment_table_finding', 'field': "'commitment_status'", 'group': 'group_id', 'kind': 'group_kind','report_date': 'report_date', 'summary': "group_id || ' (' || group_kind || '): ' || cast(positions as varchar) || ' positions | ' || coalesce(example, '')", 'seen_num': [], 'seen_text': ['group_id', 'group_version', 'rows_md5'], 'size': true},
```

- [ ] **Step 2: Write the finding model**

Create `models/intermediate/findings/int_commitment_table_finding.sql`:

```sql
-- Footnote statuses slice (2026-12-17; spec section 3): one finding per fund, report date and group over int_commitment_table_detail.
-- Columns: macro check_draft_finding, plus rows_md5 (the finding's positions, sorted). seen: group_id, group_version, rows_md5: the
-- finding is about specific positions, so a disposition reopens when one joins or leaves.
with f as (
    {{ check_draft_finding('commitment_table', ref('int_commitment_table_detail')) }}
)

, rows_list as (
    select cik, report_date, group_id
        , md5(string_agg(distinct accession || '|' || context_id, ',' order by accession || '|' || context_id)) as rows_md5
    from {{ ref('int_commitment_table_detail') }}
    group by all
)

select f.*, r.rows_md5
from f
join rows_list r on r.cik = f.cik and r.report_date = f.report_date and r.group_id = f.group_id
```

Register it in `_check_findings.yml`:

```yaml
  - name: int_commitment_table_finding
    config:
      meta:
        kind: finding
    description: >
      Footnote statuses slice, 2026-12-17. One finding per fund, report date and group: commitment marks and the fund's commitments table
      disagree. seen: group_id, group_version and the md5 of its rows.
    columns:
      - name: finding_id
        data_tests: [not_null, unique]
```

Add its row to the `seen` table of `ledger/README.md`.

- [ ] **Step 3: Cover it in the CI fixture**

The fixture's row `c-41` prints an unfunded marker and its filing prints no commitments table, so it gives one `marked_not_in_table` finding with no change to the fixture filings.

1. Add `"int_commitment_table_finding"` beside `"int_status_tag_only_finding"` in `ci/run_fixture_build.py`.
2. Read the cost and fair value of `c-41` in the fixture's raw filing and work out its value by spec section 2. Then add to `tests/ci_fixture_expected_footnotes.sql` a CTE that returns a row when `int_position_commitment_status` does not give that value to `c-41`, or gives any value to `c-42`; and a `union all` for it at the end.
3. Run `.venv\Scripts\python.exe ci\run_fixture_build.py`. Expected: the ledger test fails and names one new finding id and no other. Add that id to `tests/ci_fixture_expected_ledger.sql` as an `open` row, with a comment saying which position it is.
4. Run it again. Expected: exit code 0, ids identical across its two builds.

- [ ] **Step 4: Build and compare**

Run: `.\dbt.ps1 build --select int_commitment_table_finding+`

Run `q_before_ids.sql` again and compare with `ledger_ids_before.tsv`. Expected: every added id is of `int_commitment_table_finding`; every id gone is K1 or N6 and went in Task 1.

- [ ] **Step 5: Commit**

```bash
git commit -m "warehouse: commitment marks against the commitments table enter the ledger" -m "- One finding per fund, date and side; a disposition reopens when the rows change.
- The CI fixture covers the new source."
```

---

### Task 6: Full build and close

**Files:**
- Create: `docs/footnote_statuses_account.md`
- Modify: `docs/MODEL_MAP.md` and `docs/ledger_status.md` (both generated), `docs/HANDOFF.md`, `docs/slice_f_owner_review.md` (H10, H11, H16 closed; H5, H6 stay open), `../docs/agent_changelog.md`

- [ ] **Step 1: One full build**

Run: `.\dbt.ps1 build`
Expected: `ERROR=0`, and the same two block layout warnings as before. Run it in the background with a timer set on it.

- [ ] **Step 2: Regenerate and test**

```powershell
.venv\Scripts\python.exe scripts\model_map.py
.venv\Scripts\python.exe scripts\ledger_status.py
.venv\Scripts\python.exe -m pytest pytests -q
```

Expected: all pass (796 before this slice, plus any new ones).

- [ ] **Step 3: Write the account**

In `docs/footnote_statuses_account.md`: the numbers of the final build; findings cleared and added, by source; what the owner ruled; what was not run; the limits of spec section 8. Add a changelog entry, and a `HANDOFF.md` section that says how a new quarter's wording gets its `undrawn` ruling (sheet row, rulings file, two generator scripts, load).

- [ ] **Step 4: Commit, then ask the owner for the push and the PR into `dev`**

```bash
git commit -m "warehouse: footnote statuses slice closed on its branch"
```
