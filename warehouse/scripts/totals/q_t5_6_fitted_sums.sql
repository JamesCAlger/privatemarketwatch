-- T5 exploration (FITTED filings only, from scripts/totals/holdout_2026-11-30.csv): each block of int_block summed over its
-- members (positions: int_field_corrected fair_value where its status is normalised or corrected; lines: the printed fair
-- value of the line row) against the printed total, in printing units (10^scale times 10^-decimals of the total's
-- displayed fair value). Per fund: blocks, determined, tie, not tied, line items, no membership. The second part (after
-- the union) lists every fitted block that is not determined or does not tie. Read-only. Run from warehouse/.
with fitted as (
    select accession from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true) where role = 'fitted'
)
, blk as (
    select b.* from int_block b semi join fitted f on f.accession = b.accession
)
, unit as (
    select p.accession, p.row_index, p.context_id
        , max(power(10, coalesce(try_cast(p.scale as integer), 0))
            * power(10, -coalesce(length(regexp_extract(p.displayed_text, '\.(\d+)', 1)), 0))) as printing_unit
    from stg_filed_fact_placement p
    join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
    join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local
        and f.concept_namespace glob cm.namespace_pattern
    semi join fitted x on x.accession = p.accession
    where not p.in_hidden and p.row_index is not null
    group by 1, 2, 3
)
, member_value as (
    select m.accession, m.row_index
        , sum(case when m.member_kind = 'position' then
                case when fc.status in ('normalised', 'corrected') then fc.value end
              else lb.printed_fair_value end) as s
    from int_block_member m
    semi join fitted f on f.accession = m.accession
    left join int_field_corrected fc
        on m.member_kind = 'position' and fc.accession = m.accession and fc.context_id = m.member_context_id
        and fc.field = 'fair_value'
    left join int_block lb on m.member_kind = 'line' and lb.accession = m.accession and lb.row_index = m.member_row_index
    group by 1, 2
)
, res as (
    select b.cik, b.accession, b.report_date, b.schedule_seq, b.row_index, b.membership_status, b.membership_source
        , b.printed_label, b.label_key, b.innermost_kind, b.open_row_index, b.members, b.printed_fair_value, u.printing_unit
        , coalesce(v.s, 0) as s
        , coalesce(v.s, 0) - b.printed_fair_value as diff
    from blk b
    left join unit u on u.accession = b.accession and u.row_index = b.row_index and u.context_id = b.context_id
    left join member_value v on v.accession = b.accession and v.row_index = b.row_index
)
select 'summary' as part, cik, null as accession, null as row_index, count(*) as blocks
    , count(*) filter (where membership_status = 'determined') as determined
    , count(*) filter (where membership_status = 'determined' and diff = 0) as tie
    , count(*) filter (where membership_status = 'determined' and diff <> 0) as not_tied
    , count(*) filter (where membership_status = 'line_item') as line_item
    , count(*) filter (where membership_status = 'no_membership') as no_membership
    , null as src, null as lbl, null as diff_units
from res group by cik
union all
select 'row', cik, accession, row_index, members, null, null, null, null, null
    , membership_status || ' ' || membership_source, coalesce(printed_label, '(' || coalesce(innermost_kind, '') || ')')[1:70]
    , round(diff / printing_unit, 1)
from res where membership_status = 'no_membership' or (membership_status = 'determined' and diff <> 0)
order by part desc, cik, accession, row_index
