-- Text slice L task L4 (the plan's "changed" trigger): every table signature that holds a published position's printed row
-- has exactly one label_source rule in force at the filing's report date. A signature with none is a table nobody has read
-- (a new header after a filer's change), listed here; two rules in force for one signature and date would double rows. Tables
-- without a header (no signature) are not listed: their positions carry the reason no_header.
-- TRUE BY CONSTRUCTION TODAY (fix round 1 note): the 13 rules were written from the signatures that exist, so this finds none and
-- guards only a NEW signature or a signature that RETURNS after its rule's end date. It does not show that any rule's column
-- choice is right. Ceiling 0 (measured 0, docs/baseline_text_label_2026-11-27.md section 4): a new signature is a change to look at
-- before its quarter is accepted. A baseline test (not run in the CI fixture, whose invented funds have no label_source rule: task L10).
{{ config(severity='error', warn_if='>0', error_if='>' ~ var('baseline_max')['int_page_name_rule_covers_signature']) }}
select s.cik, s.table_signature, s.report_date, count(distinct r.rule_id) as rules, count(*) as positions
from {{ ref('int_page_position') }} pp
join {{ ref('int_page_schedule') }} s on s.accession = pp.accession and s.table_index = pp.table_index
left join {{ ref('int_page_name_rule') }} r
    on r.cik = s.cik and r.table_signature = s.table_signature
    and (r.valid_from is null or s.report_date >= r.valid_from)
    and (r.valid_to is null or s.report_date <= r.valid_to)
where pp.is_published and pp.placement_status = 'one_row' and s.table_signature is not null
group by 1, 2, 3
having count(distinct r.rule_id) <> 1
