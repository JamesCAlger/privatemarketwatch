-- T7: for the five planned 'change' cases, every block of the filing whose membership holds the changed position
-- (int_block_member), its printing unit, the change in that block's units, and how many printed rows of the FILING
-- (positions with their corrected fair value, total rows with their printed value) have an |amount| within one printing
-- unit of |delta|: a non-zero count means a coincidental equals_* hint is possible. Base data only; the trial is not
-- run here. Read-only. Run from warehouse/.
with plan as (
    select * from (values
          ('chg-large', '0001628280-26-050307', 'c-71', 1.0, 1234560000.0)
        , ('chg-x1000-odd', '0001803498-26-000031', 'c-1059', 1000.0, 0.0)
        , ('chg-x1000-round', '0001812554-26-000047', 'c-520', 1000.0, 0.0)
        , ('chg-minus2', '0001193125-26-449955', 'C_6a5e8999-ccd7-4528-a85f-a80d33573a7f', 1.0, -2000.0)
        , ('chg-plus1', '0001628280-26-056772', 'c-99', 1.0, 1000.0)
    ) v(case_id, accession, context_id, factor, delta)
)
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
, d as (
    select p.*, pv.fv, pv.fv * cast(p.factor as decimal(38, 10)) + cast(p.delta as decimal(38, 10)) - pv.fv as change
    from plan p join pv using (accession, context_id)
)
, pr as (
    select p.accession, p.context_id, 'position' as k, pv.fv as v
    from int_page_position p left join pv using (accession, context_id)
    where p.placement_status = 'one_row' and p.accession in (select accession from plan)
    union all
    select accession, context_id, 'total', printed_fair_value from int_page_total_row
    where accession in (select accession from plan)
)
, aff as (
    select d.case_id, d.accession, d.context_id, d.fv, d.change, c.row_index, c.level
        , array_to_string(list_sort(c.kinds), '+') as kinds, c.status, c.printing_unit
        , cast(d.change / c.printing_unit as double) as change_units
    from d
    join int_block_member m on m.accession = d.accession and m.member_context_id = d.context_id
    join int_block_check c on c.accession = m.accession and c.row_index = m.row_index
)
select a.*
    , (select count(*) from pr where pr.accession = a.accession and pr.context_id <> a.context_id
        and abs(abs(pr.v) - abs(a.change)) < a.printing_unit) as near_rows
from aff a
order by a.case_id, a.row_index
