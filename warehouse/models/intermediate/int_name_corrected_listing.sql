-- Text slice L final fix wave (2026-11-28, controller ruling 34): the residue listings that only the published basis after corrections can
-- see. One row per UNIT, with the columns and the unit_key form of int_text_name_worklist, so the two read as one worklist
-- (select * from int_text_name_worklist union all by name select * from int_name_corrected_listing). The residue worklist itself is part of
-- the text read and may not read the corrections (pytest test_text_models_no_production.py), so it cannot see a position that a correction
-- made published; this model can, and lists them here.
-- unit_kind    label_unparsed_no_page_row  a position published after corrections with no printed row whose label could not be read
--              (int_name_corrected reason no_page_row_whole_label: the issuer is the whole label). key_a the unparsed reason, key_b the
--              covering rule (the smallest id), family empty.
--              label_unparsed_page_row_after_corrections  (L11 part B) a position a correction made published whose printed row was found
--              after corrections (int_name_corrected page_row_found_by after_corrections) and whose label could not be read
--              (label_unparsed_reason not null). The page value is published; the label is unparsed, as the read's label_unparsed units
--              are for positions it can see (owner item 3: leave them unparsed and listed). Keys as above.
-- proposable   false: a listing, never a proposal. The head cut needs the printed headings above the position (int_position_heading), which
--              exist only for positions placed before corrections, so no label rule proposal can read these labels.
-- No fund name, no CIK and no format text is written here. Consistency, not correctness; no page was read by a person.
with rows_ as (
    select n.cik, n.accession, n.context_id, n.report_date, n.label_unparsed_reason, o.covering_rule_id, r.core
        , case when n.page_row_found_by = 'after_corrections' then 'label_unparsed_page_row_after_corrections'
               else 'label_unparsed_no_page_row' end as unit_kind
    from {{ ref('int_name_corrected') }} n
    left join {{ ref('int_label_outcome') }} o on o.accession = n.accession and o.context_id = n.context_id
    left join {{ ref('int_label_read') }} r on r.accession = n.accession and r.context_id = n.context_id
    where n.field = 'issuer'
      and (n.reason = 'no_page_row_whole_label'
           or (n.page_row_found_by = 'after_corrections' and n.label_unparsed_reason is not null))
)

, units as (
    select unit_kind, cik, coalesce(label_unparsed_reason, '') as key_a
        , coalesce(min(covering_rule_id), '') as key_b, '' as family
        , count(*) as rows_in_unit, count(distinct core) as distinct_texts
        , min(report_date) as first_report_date, max(report_date) as last_report_date
        , string_agg(distinct cast(report_date as varchar), ',' order by cast(report_date as varchar)) as quarters
        , false as proposable, cast(null as varchar) as proposal_kind
        , case unit_kind
            when 'label_unparsed_no_page_row' then 'the position has no printed row, so the head cut has no headings to cut at and no label rule can be checked against the page: an owner question (publish the whole label, or leave the name empty)'
            else 'the printed row was found after corrections, so the label side has no printed headings to cut the head at; the page value is published and the label is held beside it (N4 and N5 _corrected)'
          end as why_not
    from rows_
    group by unit_kind, cik, coalesce(label_unparsed_reason, '')
)

select
    substr(md5(concat_ws('|', unit_kind, cik, key_a, key_b, family)), 1, 16) as unit_key
    , *
from units
