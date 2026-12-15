-- Slice 6 S7 (2026-12-15; plan S7 and the owner ruling "a count must be taken at the final value"): the rows of the former warning
-- test baseline_int_label_unparsed, now a ledger finding source. One row per published position whose label a fund's label_split rule
-- covers by date and that no rule could read (int_label_outcome outcome unparsed): the label is read whole and the position's published
-- issuer and instrument text are graded untested. The condition is the test's own; published is the final table's (int_observation,
-- one row per published position), which gave the same 285 rows at the start (scripts/slice6/q_s7_label_unparsed_final.sql).
--   group_id         label_unparsed (seed check_group, check label_unparsed)
--   unparsed_reason  the reader's reason, with the test's suffix: _page_row_after_corrections where the printed row was found only after
--                    corrections, _no_page_row where none was found (a finding key: one finding per fund and reason)
--   fair_value       the warehouse's own final fair value of the position (int_observation), for the finding's size
-- 175 of the 285 rows at the start are also rows of int_text_name_finding (constraint N9); this source keeps the test's whole condition.
-- Reads the label read, the page name cells and int_observation: no production file, value or id.
select
    o.accession
    , o.context_id
    , o.cik
    , o.report_date
    , 'label_unparsed' as group_id
    , coalesce(o.unparsed_reason, '')
        || case when pc.accession is not null then ''
                when npc.placement_status = 'one_row' then '_page_row_after_corrections'
                else '_no_page_row' end as unparsed_reason
    , ob.fair_value
    , coalesce(o.unparsed_reason, '') || ' | ' || coalesce(ob.issuer, '') || ' | ' || o.accession || ' ' || o.context_id as example
from {{ ref('int_label_outcome') }} o
join {{ ref('int_observation') }} ob on ob.accession = o.accession and ob.context_id = o.context_id
left join {{ ref('int_page_name_cell') }} pc on pc.accession = o.accession and pc.context_id = o.context_id
left join {{ ref('int_name_corrected_page_cell') }} npc on npc.accession = o.accession and npc.context_id = o.context_id
where o.outcome = 'unparsed'
