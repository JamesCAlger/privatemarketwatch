-- T5 exploration (FITTED filings only): the general steps (label_match / member_match: positions between the matched
-- heading and the total; fund_total: every position above the total in its schedule), published positions after
-- corrections, summed against the printed total. Per fund and close_by: blocks, tie, not tied, undetermined.
-- Read-only. Run from warehouse/.
with fitted as (
    select accession from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true) where role = 'fitted'
)
, pos as (
    select r.accession, r.context_id, coalesce(p.row_index, nc.row_index) as row_index
        , coalesce(s.schedule_seq, nc.schedule_seq) as schedule_seq
        , case when fc.status in ('normalised', 'corrected') then fc.value end as fv
    from int_row_corrected r
    semi join fitted f on f.accession = r.accession
    left join int_page_position p on p.accession = r.accession and p.context_id = r.context_id and p.placement_status = 'one_row'
    left join int_page_schedule s on s.accession = p.accession and s.table_index = p.table_index
    left join int_name_corrected_page_cell nc on nc.accession = r.accession and nc.context_id = r.context_id and nc.row_index is not null
    left join int_field_corrected fc on fc.accession = r.accession and fc.context_id = r.context_id and fc.field = 'fair_value'
    where r.is_published
)
, unit as (
    select p.accession, p.row_index, p.context_id
        , max(power(10, coalesce(try_cast(p.scale as integer), 0))
            * power(10, -coalesce(length(regexp_extract(p.displayed_text, '\.(\d+)', 1)), 0))) as printing_unit
    from stg_filed_fact_placement p
    join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
    join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
    semi join fitted x on x.accession = p.accession
    where not p.in_hidden and p.row_index is not null
    group by 1, 2, 3
)
, tot as (
    select t.*, c.close_by, c.matched_row_index, u.printing_unit
        , case when c.close_by = 'fund_total' then -1
               when c.close_by in ('label_match', 'member_match') then c.matched_row_index end as open_row
    from int_page_total_row t
    semi join fitted f on f.accession = t.accession
    join int_page_heading_close c on c.accession = t.accession and c.row_index = t.row_index
    left join unit u on u.accession = t.accession and u.row_index = t.row_index and u.context_id = t.context_id
    where t.status = 'aggregate' and t.twin_of is null
)
, summed as (
    select t.cik, t.accession, t.row_index, t.close_by, t.label_kind, t.printed_label, t.printed_fair_value, t.printing_unit, t.open_row
        , count(p.context_id) as n, coalesce(sum(p.fv), 0) as s
    from tot t
    left join pos p on p.accession = t.accession and p.schedule_seq = t.schedule_seq and p.row_index > t.open_row and p.row_index < t.row_index
    group by all
)
select cik, close_by, count(*) as blocks
    , count(*) filter (where open_row is null) as undetermined
    , count(*) filter (where open_row is not null and n = 0) as empty
    , count(*) filter (where open_row is not null and n > 0 and s = printed_fair_value) as tie
    , count(*) filter (where open_row is not null and n > 0 and s <> printed_fair_value) as not_tied
from summed group by all order by 1, 2
