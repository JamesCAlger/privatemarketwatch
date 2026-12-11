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
-- Task I3 (2026-12-07), from the industry block check (int_industry_block), for each published position with an industry_text in
-- a TIED industry block of that status (where several such blocks hold it, the innermost: fewest published positions, then the
-- lowest total row, then block_id; block_id names it):
--   tied_block_names_another_industry   the block ties and its positions carry the position's industry, but neither its label nor
--                                    its tagged member names it. Held: the member as filed (held_source block_member), or the
--                                    printed label where the block has no member (block_label); held_rule_id the member's
--                                    industry_member rule, where one is in force
--   tied_block_holds_several_industries the block ties and its published positions carry two or more industries. Held: the
--                                    block's industries joined by ' | ' (held_source block_industries)
--   block_name: what names the block in the finding key: 'member:' and the member as filed, else 'label:' and its label key.
-- value: the heading read's text (the published industry_text where the reading is industry; the heading text otherwise).
-- rule_id: the industry_heading rule; held_rule_id: the label's label_split rule, or the industry_heading rule for the corrected
-- page. int_industry_finding groups by fund, constraint and the two rule keys. Production is not compared here (task I7).
-- A difference between two texts the same filer typed is a finding, not proof that either is wrong. A tied block says the rows
-- under it sum to the filer's subtotal; it does not say which of the two names is right.
with block_flag as (
    select r.accession, r.context_id, r.cik, r.report_date, r.heading_text, r.industry_text, r.rule_id
        , b.block_id, b.check_status, b.member, b.printed_label, b.label_key, b.member_rule_id, b.industry_texts
    from {{ ref('int_industry_read') }} r
    join {{ ref('int_block_member') }} bm
        on bm.accession = r.accession and bm.member_context_id = r.context_id and bm.member_kind = 'position'
    join {{ ref('int_industry_block') }} b on b.accession = bm.accession and b.row_index = bm.row_index
    where r.industry_text is not null and b.check_status in ('names_another', 'several_industries')
    qualify row_number() over (
        partition by r.accession, r.context_id, b.check_status order by b.positions_published, b.row_index, b.block_id) = 1
)

select accession, context_id, cik, report_date
    , 'label_differs_from_heading' as constraint_name
    , label_text as held_value
    , 'label' as held_source
    , label_rule_id as held_rule_id
    , heading_text as value
    , industry_text
    , rule_id
    , null::varchar as block_id
    , null::varchar as block_name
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
    , null::varchar
    , null::varchar
from {{ ref('int_industry_read') }}
where corrected_page_check = 'differ'
union all
select accession, context_id, cik, report_date
    , case check_status
        when 'names_another' then 'tied_block_names_another_industry'
        else 'tied_block_holds_several_industries'
      end
    , case
        when check_status = 'several_industries' then array_to_string(industry_texts, ' | ')
        else coalesce(member, printed_label)
      end
    , case
        when check_status = 'several_industries' then 'block_industries'
        when member is not null then 'block_member'
        else 'block_label'
      end
    , case when check_status = 'names_another' then member_rule_id end
    , heading_text
    , industry_text
    , rule_id
    , block_id
    , case when member is not null then 'member:' || member else 'label:' || label_key end
from block_flag
