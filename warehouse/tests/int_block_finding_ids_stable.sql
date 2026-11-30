-- Totals slice T6: THIS TEST IS STRUCTURAL. A block finding id is a function of its stable parts alone, recomputed here:
-- block findings md5('block' | cik | report_date | schedule_seq | block_key | label_key), layout findings
-- md5('layout' | cik | layout_key), first 16 hex characters. No accession, row number or count enters an id (T5 ruling 1,
-- owner answer 2). An id used twice, or a block finding with no block key, fails. Ceiling 0, error. That the ids are the
-- same across two builds is shown by the CI fixture (step 8, ci/run_fixture_build.py).
select finding_id, 'id is not md5 of its parts' as problem
from {{ ref('int_block_finding') }}
where finding_id is distinct from case
    when finding_kind = 'layout_not_described' then left(md5('layout|' || cik || '|' || layout_key), 16)
    else left(md5('block|' || cik || '|' || cast(report_date as varchar) || '|' || cast(schedule_seq as varchar) || '|'
        || block_key || '|' || label_key), 16)
  end
union all
select finding_id, 'id used twice'
from {{ ref('int_block_finding') }} group by finding_id having count(*) > 1
union all
select finding_id, 'block finding with an id part missing'
from {{ ref('int_block_finding') }}
where finding_kind <> 'layout_not_described'
  and (report_date is null or schedule_seq is null or block_key is null or label_key is null)
