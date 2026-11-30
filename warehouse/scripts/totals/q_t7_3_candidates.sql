-- T7: candidate members for seeded cases, FITTED filings only (stg_totals_holdout). A block that ties with 3 to 12
-- members; a position member whose |fair value| no other printed row of the schedule (position or total row, any
-- block) matches within one printing unit (clash = 0), so a hint can only come from the seeded mechanism; the next
-- block of the same level and kinds in the schedule (for a move) and whether it already holds the member. Base data
-- only (int_block_check of the untouched build, int_block_member, int_field_corrected); the trial is not run here.
-- Read-only. Run from warehouse/.
with fit as (select accession from stg_totals_holdout where filing_role = 'fitted')
, pv as (
    select accession, context_id, cast(value as decimal(38, 10)) as fv
    from int_field_corrected where field = 'fair_value' and status in ('normalised', 'corrected')
)
, blk as (
    select c.*, array_to_string(list_sort(c.kinds), '+') as kk
        , lead(c.row_index) over (partition by c.accession, c.schedule_seq, c.level, array_to_string(list_sort(c.kinds), '+')
            order by c.row_index) as next_row
        , lead(c.block_key) over (partition by c.accession, c.schedule_seq, c.level, array_to_string(list_sort(c.kinds), '+')
            order by c.row_index) as next_key
        , lead(c.status) over (partition by c.accession, c.schedule_seq, c.level, array_to_string(list_sort(c.kinds), '+')
            order by c.row_index) as next_status
        , lead(c.printing_unit) over (partition by c.accession, c.schedule_seq, c.level, array_to_string(list_sort(c.kinds), '+')
            order by c.row_index) as next_unit
    from int_block_check c semi join fit f on f.accession = c.accession
    where c.status in ('ties', 'not_tied')
)
, mem as (
    select m.accession, m.row_index, m.member_context_id, m.member_row_index, pv.fv
        , row_number() over (partition by m.accession, m.row_index order by m.member_row_index) as rn
        , count(*) over (partition by m.accession, m.row_index) as n
    from int_block_member m
    semi join fit f on f.accession = m.accession
    join pv on pv.accession = m.accession and pv.context_id = m.member_context_id
    where m.member_kind = 'position' and m.member_schedule_seq = m.schedule_seq
)
, pr as (
    select p.accession, s.schedule_seq, p.row_index, p.context_id, 'position' as k, pv.fv as v
    from int_page_position p
    join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    semi join fit f on f.accession = p.accession
    left join pv on pv.accession = p.accession and pv.context_id = p.context_id
    where p.placement_status = 'one_row'
    union all
    select t.accession, t.schedule_seq, t.row_index, t.context_id, 'total', t.printed_fair_value
    from int_page_total_row t semi join fit f on f.accession = t.accession
)
, cand as (
    select b.cik, b.accession, b.report_date, b.schedule_seq, b.row_index, b.block_key, b.level, b.kk, b.status
        , b.printing_unit, b.member_count, m.member_context_id, m.member_row_index, m.fv, m.rn, m.n
        , cast(m.fv / b.printing_unit as double) as units
        , b.next_row, b.next_key, b.next_status, b.next_unit
        , exists (select 1 from int_block_member x where x.accession = b.accession and x.row_index = b.next_row
                  and x.member_context_id = m.member_context_id) as next_holds
    from blk b join mem m on m.accession = b.accession and m.row_index = b.row_index
    where b.status = 'ties' and b.member_count between 3 and 12 and m.fv > 100 * b.printing_unit
)
, clash as (
    select c.accession, c.row_index, c.member_context_id, count(pr.row_index) as clash
    from cand c
    left join pr on pr.accession = c.accession and pr.schedule_seq = c.schedule_seq
        and abs(abs(pr.v) - abs(c.fv)) < c.printing_unit
        and not (pr.k = 'position' and pr.context_id = c.member_context_id)
    group by all
)
select c.* exclude (block_key, next_key, report_date, status), k.clash
from cand c join clash k using (accession, row_index, member_context_id)
where k.clash = 0 and c.rn <= 2
qualify row_number() over (partition by c.accession, c.level, c.kk, c.rn order by c.row_index) <= 2
order by c.cik, c.report_date, c.level, c.kk, c.row_index, c.rn
