-- T6: every not_tied block (int_block_check) with its difference in printing units, hints and what each hint matched.
-- Read-only. Run from warehouse/.
select cik, filing_role, report_date, row_index, level, coalesce(printed_label, '(' || coalesce(innermost_kind, '') || ')')[1:45] as label
    , membership_source[1:40] as source, member_count, members_unpublished, round(difference_units, 1) as units
    , array_to_string(hints, ',') as hints, array_to_string(hint_rows, '; ')[1:120] as hint_rows
from int_block_check
where status = 'not_tied'
order by cik, report_date, row_index
