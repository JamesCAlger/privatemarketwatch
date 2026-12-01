-- Totals slice T3: THIS TEST IS STRUCTURAL. A printed-total-row finding id is a function of its key alone: the first 16
-- hex characters of md5(cik | report_date | status | schedule_identity | finding_key [ | id_schedule_key ]), recomputed
-- here (final fix wave 2026-12-01: schedule_identity replaced schedule_seq, the table ordinal); two ids for one key
-- fail. An id used for two keys is the generic unique test on finding_id (the branch that repeated it here was dropped
-- in the T12 sweep). No accession, row number or count enters the id. Ceiling 0, error. That the ids are the same across
-- two builds is shown by the CI fixture (step 8, ci/run_fixture_build.py).
select finding_id, 'id is not md5 of its key' as problem
from {{ ref('int_page_total_row_finding') }}
where finding_id <> left(md5(cik || '|' || cast(report_date as varchar) || '|' || status || '|'
    || schedule_identity || '|' || finding_key || coalesce('|' || id_schedule_key, '')), 16)
union all
select cik || status || finding_key, 'two ids for one key'
from {{ ref('int_page_total_row_finding') }}
group by cik, report_date, status, schedule_identity, id_schedule_key, finding_key having count(distinct finding_id) > 1
