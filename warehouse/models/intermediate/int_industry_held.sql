-- Text slice I task I2 (2026-12-07): the industry values held beside the field, never written into it. One row per held value:
-- (accession, context_id, constraint_name). From int_industry_read (published positions after corrections).
-- Constraints:
--   label_differs_from_heading       the label's heading part at the rule's industry level (one fund today) differs from the heading
--                                    read (page keys compared). The heading is published (industry_text when its reading is
--                                    industry); the label's text is held. The label is cut at the printed headings, so it is not
--                                    an independent check: a difference says the cut and the heading read disagree
--   corrected_page_differs_from_page a position read both by the page (int_industry_heading_match) and on the row a correction
--                                    placed it on (int_industry_corrected_page) with different headings at the level. The page
--                                    read leads; the corrected page heading is held
-- value: the heading read's text (the published industry_text where the reading is industry; the heading text otherwise).
-- rule_id: the industry_heading rule; held_rule_id: the label's label_split rule, or the industry_heading rule for the corrected
-- page. int_industry_finding groups by fund, constraint and the two rule keys. Production is not compared here (task I7).
-- A difference between two texts the same filer typed is a finding, not proof that either is wrong.
select accession, context_id, cik, report_date
    , 'label_differs_from_heading' as constraint_name
    , label_text as held_value
    , 'label' as held_source
    , label_rule_id as held_rule_id
    , heading_text as value
    , industry_text
    , rule_id
from {{ ref('int_industry_read') }}
where label_check = 'differ'
union all
select accession, context_id, cik, report_date
    , 'corrected_page_differs_from_page'
    , corrected_page_heading_text
    , 'corrected_page'
    , rule_id
    , page_heading_text
    , industry_text
    , rule_id
from {{ ref('int_industry_read') }}
where corrected_page_check = 'differ'
