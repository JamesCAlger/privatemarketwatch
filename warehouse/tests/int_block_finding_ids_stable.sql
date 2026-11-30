-- Totals slice T6: THIS TEST IS STRUCTURAL. A block id is a function of its stable parts alone, recomputed here:
-- md5('block' | cik | report_date | schedule_identity | block_key [ | id_label_key ]) for every block of int_block_check
-- (fix round 1, controller ruling 19: the schedule by what it holds, not its ordinal; the label key only where two blocks
-- would otherwise share an id), and md5('layout' | cik | layout_key) for layout findings; first 16 hex characters. No
-- accession, row number, table ordinal (unless schedule_identity fell back to it) or count enters an id (T5 ruling 1, owner
-- answer 2). Fails on: an id that is not its parts' md5; an id used by two blocks (over all blocks, not only findings);
-- an id used twice among findings; a block finding whose id is not its block's id; an id_label_key set where it is not
-- needed. Ceiling 0, error. The CI fixture shows the ids are the same across two builds (step 8, ci/run_fixture_build.py).
select block_id as finding_id, 'block id is not md5 of its parts' as problem
from {{ ref('int_block_check') }}
where block_id is distinct from left(md5('block|' || cik || '|' || cast(report_date as varchar) || '|' || schedule_identity
    || '|' || block_key || coalesce('|' || id_label_key, '')), 16)
union all
select block_id, 'block id used by two blocks'
from {{ ref('int_block_check') }} group by block_id having count(*) > 1
union all
select min(block_id), 'id_label_key set where the block is alone'
from {{ ref('int_block_check') }}
group by accession, schedule_identity, block_key
having count(*) = 1 and bool_or(id_label_key is not null)
union all
select finding_id, 'layout id is not md5 of its parts'
from {{ ref('int_block_finding') }}
where finding_kind = 'layout_not_described'
  and finding_id is distinct from left(md5('layout|' || cik || '|' || layout_key), 16)
union all
select f.finding_id, 'block finding id is not its block''s id'
from {{ ref('int_block_finding') }} f
where f.finding_kind <> 'layout_not_described'
  and not exists (select 1 from {{ ref('int_block_check') }} c where c.block_id = f.finding_id
                  and c.cik = f.cik and c.report_date = f.report_date and c.block_key = f.block_key)
union all
select finding_id, 'id used twice'
from {{ ref('int_block_finding') }} group by finding_id having count(*) > 1
