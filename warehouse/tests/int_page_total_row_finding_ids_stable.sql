-- Totals slice T3: THIS TEST IS STRUCTURAL. A printed-total-row finding id is a function of its key alone: the first 16
-- hex characters of md5(cik | report_date | status | schedule_seq | finding_key), recomputed here; an id used for two
-- keys, or two ids for one key, fail. No accession, row number or count enters the id. Ceiling 0, error. That the ids
-- are the same across two builds is shown by the CI fixture (step 8, ci/run_fixture_build.py).
select finding_id, 'id is not md5 of its key' as problem
from {{ ref('int_page_total_row_finding') }}
where finding_id <> left(md5(cik || '|' || cast(report_date as varchar) || '|' || status || '|'
    || cast(schedule_seq as varchar) || '|' || finding_key), 16)
union all
select finding_id, 'id used for two keys'
from {{ ref('int_page_total_row_finding') }} group by finding_id having count(*) > 1
union all
select cik || status || finding_key, 'two ids for one key'
from {{ ref('int_page_total_row_finding') }}
group by cik, report_date, status, schedule_seq, finding_key having count(distinct finding_id) > 1
