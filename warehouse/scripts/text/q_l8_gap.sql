-- Text slice L task L8 (2026-11-28): the gap between the measured expectations of the brief (issuer context-keyed 212 of 244 equal the
-- printed cell; instrument 132 of 134 where a cell exists; scripts/text/q_l0_relabels.sql, which compares letters and digits only,
-- against the printed cell of a published position) and the strict comparison with the READ value. For the context-keyed stores
-- (row_corrections_by_context): per fund and part, the class against the read (agree, punctuation_only, case_only, different, no read
-- value, not a position) and whether the position is published and how the page cell was cut. Read-only.
with c as (
    select n.correction_id, n.cik, n.field_row as part, n.accession, n.context_id, n.difference_kind, n.value_before, n.value_after
        , n.read_source, a.outcome, a.reason, a.store
    from int_correction_name n
    join int_correction_application a using (correction_id, accession, context_id)
    where a.store = 'row_corrections_by_context'
)
, all_c as (
    -- the context-keyed corrections that did not reach the name model (screen or position stops)
    select a.correction_id, a.cik, case a.field when 'issuer_name' then 'issuer' else 'instrument_text' end as part, a.accession, a.context_id
        , null::varchar as difference_kind, null::varchar as value_before, null::varchar as value_after, null::varchar as read_source
        , a.outcome, a.reason, a.store
    from int_correction_application a
    where a.store = 'row_corrections_by_context' and a.field in ('issuer_name', 'instrument_description') and a.step = 'text'
      and not exists (select 1 from int_correction_name n where n.correction_id = a.correction_id and n.accession = a.accession and n.context_id = a.context_id)
    union all
    select * from c
)
select x.cik, x.part
    , coalesce(x.difference_kind, case when x.value_before is null then 'no_read_value' else 'n/a' end) as class_vs_read
    , x.outcome || '|' || coalesce(x.reason, '') as outcome
    , p.accession is not null as published_page_position
    , coalesce(p.instrument_cut, 'no_page_row') as cell_cut
    , count(*) as corrections
from all_c x
left join int_page_name_cell p on p.accession = x.accession and p.context_id = x.context_id
group by all
order by 1, 2, 3, 4, 5, 6
