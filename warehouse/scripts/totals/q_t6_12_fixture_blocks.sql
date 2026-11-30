-- T6: the blocks and block findings of a CI fixture database (run on <work>/ci.duckdb). Read-only.
select 'check' as part, cik, row_index, context_id, coalesce(printed_label, '-') as label, level, label_kind, status
    , cast(filed_value as double) as filed, cast(our_sum as double) as our_sum, difference_units
    , array_to_string(hints, ',') as hints, array_to_string(member_context_ids, ',') as members, null as id
from int_block_check
union all
select 'finding', cik, null, null, coalesce(printed_label, '-'), level, finding_kind, coalesce(layout_key, block_key)
    , cast(filed_value as double), cast(our_sum as double), difference_units, array_to_string(hints, ','), null, finding_id
from int_block_finding
order by 1, 2, 3
