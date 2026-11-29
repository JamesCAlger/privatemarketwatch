-- Text slice L task L3: published labels a fund rule covers by date and that could not be read (outcome unparsed). Listed
-- here, not dropped: each is read as the whole label an issuer (default rule), graded untested, and goes to task L6.
-- Ceiling baseline_max.int_label_unparsed (total) and per fund and reason in tests/int_label_unparsed_fund_ceiling.sql; measured
-- 2026-11-27 in docs/baseline_text_label_2026-11-27.md section 3 (scripts/text/q_l3_outcome_fund.sql).
-- Final fix wave (2026-11-28, ruling 34): published means published after corrections (int_row_corrected), the one published basis; the
-- reason carries the suffix _no_page_row for a position with no printed row. 235 -> 285 (+50 such positions, one fund; scripts/text/q_lf_basis.sql).
-- L11 part B: _page_row_after_corrections instead where the printed row was found after corrections (int_name_corrected_page_cell); total unchanged.
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_label_unparsed']) }}
select o.cik, o.accession, o.context_id, o.report_date
    , coalesce(o.unparsed_reason, '')
        || case when pc.accession is not null then ''
                when npc.placement_status = 'one_row' then '_page_row_after_corrections'
                else '_no_page_row' end as unparsed_reason
from {{ ref('int_label_outcome') }} o
join {{ ref('int_row_corrected') }} r on r.accession = o.accession and r.context_id = o.context_id and r.is_published
left join {{ ref('int_page_name_cell') }} pc on pc.accession = o.accession and pc.context_id = o.context_id
left join {{ ref('int_name_corrected_page_cell') }} npc on npc.accession = o.accession and npc.context_id = o.context_id
where o.outcome = 'unparsed'
