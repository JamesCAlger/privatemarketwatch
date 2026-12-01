-- Totals slice T6: the statuses and hints of int_block_check are consistent. Error, ceiling 0.
--   every hint is in the list; 'none' stands alone; hints are set on not_tied rows only and never empty there
--   a status agrees with its numbers: ties has difference 0, not_tied a non-zero difference, line_item and no_membership
--   no sum; ties, not_tied, partial and empty have a printing unit (difference_units needs one)
--   fix round 1: no ties or not_tied block has a member without a counted value (such a block is partial or empty)
select accession, row_index, 'hint not in the list: ' || h as problem
from (select accession, row_index, unnest(hints) as h from {{ ref('int_block_check') }})
where h not in ('equals_one_member', 'equals_adjacent_row', 'equals_row_in_block', 'neighbour_offsets', 'multiple_of_1000',
    'rounding_1_2_units', 'scale_slip_1000', 'none')
union all
select accession, row_index, 'none beside another hint'
from {{ ref('int_block_check') }} where list_contains(hints, 'none') and len(hints) > 1
union all
select accession, row_index, 'hints set off not_tied, or missing on not_tied'
from {{ ref('int_block_check') }}
where (status = 'not_tied') <> (hints is not null) or len(hints) = 0
union all
select accession, row_index, 'status does not agree with its numbers: ' || status
from {{ ref('int_block_check') }}
where (status = 'ties' and difference is distinct from 0)
   or (status = 'not_tied' and (difference is null or difference = 0))
   or (status in ('line_item', 'no_membership') and our_sum is not null)
   or (status in ('ties', 'not_tied', 'partial', 'empty') and printing_unit is null)
union all
select accession, row_index, status || ' with a member that has no counted value'
from {{ ref('int_block_check') }}
where status in ('ties', 'not_tied') and members_without_value > 0
