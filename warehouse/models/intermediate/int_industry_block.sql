-- Text slice I task I3 (2026-12-07): the industry block check. One row per industry block: a block of int_block_check whose
-- innermost kind is industry (a printed total row tagged on the industry axis): (accession, row_index), block_id.
--
-- The check is against a number the filer computed separately: a block ties (int_block_check status ties) when the sum of the
-- rows under the heading equals the printed subtotal. It tests WHICH ROWS sit under a heading, not that the heading names the
-- right industry. The name test below is a string test between texts the same filer printed or tagged.
--
-- What names the block's industry (both kept; named_by says which matched):
--   label   the printed total label with its leading "Total" removed (int_block_check label_key, macro page_total_label_key),
--           reduced like a heading by macro industry_heading_name_key: letters and digits, the letters "and" removed. '' when
--           the total is printed with no label.
--   member  the block context's member on an industry axis (seed aggregate_axis kind industry, standard prefix only), as filed;
--           it names an industry by string (macro industry_member_name_key equals the industry's industry_heading_name_key) or
--           through an industry_member rule of the fund in force at the report date (int_industry_member_rule; the rule's
--           industry_key against the industry's page key). One member per block on the five funds (I0 section 3); the smallest
--           is kept if a context ever carried two.
-- label_names_industry / member_names_industry: each test on its own (null where the block has no label / no member, or not
-- one industry), so a block whose label names the industry and whose member names another can be counted.
-- label_member_differ (final fix wave, 2026-12-08): true where the block has both a label and a member, one industry, and exactly
-- one of the two names it (the label and the member name different things); false where both or neither name it; null where
-- the block lacks either or has not one industry. Not a finding (the I3 brief allowed "label or member"); listed for the owner.
-- Route order (final fix wave, 2026-12-08, controller ruling after the whole-branch review): named_by reports the strongest
-- INDEPENDENT evidence first: member_string (the tagged member names the industry by its own text, a test independent of the
-- heading read), then label (the block is opened at the heading equal to the label, so the label agrees by construction), then
-- member_rule (the rules were written from the nearest heading). Before 2026-12-08 label came first and hid member_string where
-- both held. The order changes the route recorded, never check_status nor the grade.
-- The block's positions: its published position members (int_block_member is_published), with the industry_text task I2 read
-- for them (int_industry_read_ungraded). An industry is its page key (macro page_heading_key of industry_text).
--
-- check_status, the first that applies:
--   not_tied            the block does not tie (block_status: not_tied, no_membership, partial, empty). Its positions are not
--                       graded by it
--   no_industry_text    it ties, and none of its published positions has an industry_text (a not-industry section, a joint
--                       venture's own schedule, no published member)
--   several_industries  it ties, and its published positions carry two or more industries (a finding)
--   no_name             it ties with one industry, and it has neither a label (label_key empty or null) nor an industry member
--   named_same          it ties with one industry, and the label or the member names that industry (named_by: member_string,
--                       else label, else member_rule)
--   names_another       it ties with one industry, and neither the label nor the member names it (a finding: the member names
--                       another industry or a company, or by a word no rule reads)
-- A position that sits in a tied block also holding positions with no industry_text is counted in positions_without_industry;
-- the block's industry is that of the positions that have one.
with blk as (
    select accession, cik, report_date, schedule_seq, row_index, context_id, block_id, block_key, filing_role
        , status as block_status, membership_source, printed_label, label_key
        , regexp_replace(label_key, '[^a-z0-9]|and', '', 'g') as label_name_key
    from {{ ref('int_block_check') }}
    where innermost_kind = 'industry'
)

, industry_axis as (
    select axis from {{ ref('aggregate_axis') }} where kind = 'industry'
)

, member as (
    select b.accession, b.row_index, min(m.member) as member
    from blk b
    join {{ ref('stg_filed_context_member') }} m on m.accession = b.accession and m.context_id = b.context_id
    join industry_axis a on a.axis = regexp_replace(m.axis, '^.*:', '') and {{ aggregate_axis_standard_prefix('m.axis') }}
    group by 1, 2
)

, member_rule as (
    select b.accession, b.row_index, min(r.rule_id) as member_rule_id, min(r.industry_key) as member_rule_industry_key
        , min(r.industry_printed) as member_rule_industry
    from blk b
    join member m on m.accession = b.accession and m.row_index = b.row_index
    join {{ ref('int_industry_member_rule') }} r
        on r.cik = b.cik and r.member = m.member and {{ industry_rule_in_force('r', 'b.report_date') }}
    group by 1, 2
)

, position as (
    select bm.accession, bm.row_index, bm.member_context_id as context_id, bm.is_published
        , r.industry_text
        , case when r.industry_text is not null then {{ page_heading_key('r.industry_text') }} end as industry_key
    from {{ ref('int_block_member') }} bm
    semi join blk b on b.accession = bm.accession and b.row_index = bm.row_index
    left join {{ ref('int_industry_read_ungraded') }} r on r.accession = bm.accession and r.context_id = bm.member_context_id
    where bm.member_kind = 'position'
)

, position_count as (
    select accession, row_index
        , count(*) as positions
        , count(*) filter (where is_published) as positions_published
        , count(*) filter (where is_published and industry_text is null) as positions_without_industry
        , count(distinct industry_key) filter (where is_published) as industries
        , list_sort(list_distinct(list(industry_text) filter (where is_published and industry_text is not null)))
            as industry_texts
        , list_sort(list_distinct(list(industry_key) filter (where is_published and industry_key is not null))) as industry_keys
        , min(industry_text) filter (where is_published) as industry_text
        , min(industry_key) filter (where is_published) as industry_key
    from position
    group by 1, 2
)

, joined as (
    select b.*
        , m.member
        , case when m.member is not null then {{ industry_member_name_key('m.member') }} end as member_name_key
        , mr.member_rule_id, mr.member_rule_industry_key, mr.member_rule_industry
        , coalesce(p.positions, 0) as positions
        , coalesce(p.positions_published, 0) as positions_published
        , coalesce(p.positions_without_industry, 0) as positions_without_industry
        , coalesce(p.industries, 0) as industries
        , p.industry_texts
        , p.industry_keys
        , case when p.industries = 1 then p.industry_text end as industry_text
        , case when p.industries = 1 then p.industry_key end as industry_key
        , case when p.industries = 1 then {{ industry_heading_name_key('p.industry_text') }} end as industry_name_key
    from blk b
    left join member m on m.accession = b.accession and m.row_index = b.row_index
    left join member_rule mr on mr.accession = b.accession and mr.row_index = b.row_index
    left join position_count p on p.accession = b.accession and p.row_index = b.row_index
)

, named as (
    select j.*
        , case
            when j.industry_name_key is null then null
            when j.member_name_key = j.industry_name_key then 'member_string'
            when j.label_name_key <> '' and j.label_name_key = j.industry_name_key then 'label'
            when j.member_rule_industry_key = j.industry_key then 'member_rule'
          end as named_by
        , case when j.industry_name_key is not null and j.label_name_key <> ''
               then j.label_name_key = j.industry_name_key end as label_names_industry
        , case when j.industry_name_key is not null and j.member is not null
               then coalesce(j.member_name_key = j.industry_name_key or j.member_rule_industry_key = j.industry_key, false)
          end as member_names_industry
    from joined j
)

select
    accession
    , cik
    , report_date
    , schedule_seq
    , row_index
    , context_id
    , block_id
    , block_key
    , filing_role
    , block_status
    , membership_source
    , printed_label
    , label_key
    , label_name_key
    , member
    , member_name_key
    , member_rule_id
    , member_rule_industry
    , member_rule_industry_key
    , positions
    , positions_published
    , positions_without_industry
    , industries
    , industry_texts
    , industry_keys
    , industry_text
    , industry_key
    , named_by
    , label_names_industry
    , member_names_industry
    , case when label_names_industry is not null and member_names_industry is not null
           then label_names_industry <> member_names_industry end as label_member_differ
    , case
        when block_status <> 'ties' then 'not_tied'
        when industries = 0 then 'no_industry_text'
        when industries > 1 then 'several_industries'
        when coalesce(label_name_key, '') = '' and member is null then 'no_name'
        when named_by is not null then 'named_same'
        else 'names_another'
      end as check_status
from named
