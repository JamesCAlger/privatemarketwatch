-- T7: position members with a corrected fair value of exactly 0 in tying blocks of the FITTED filings (for the
-- blind-spot case: dropping such a member leaves the block tied). Read-only. Run from warehouse/.
with fit as (select accession from stg_totals_holdout where filing_role = 'fitted')
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
select c.cik, c.accession, c.row_index, c.level, array_to_string(list_sort(c.kinds), '+') as kinds, c.member_count
    , m.member_context_id, m.member_row_index, pv.fv
from int_block_check c
semi join fit f on f.accession = c.accession
join int_block_member m on m.accession = c.accession and m.row_index = c.row_index and m.member_kind = 'position'
join pv on pv.accession = m.accession and pv.context_id = m.member_context_id
where c.status = 'ties' and pv.fv = 0 and c.member_count between 3 and 12
order by c.cik, c.accession, c.row_index
limit 20
