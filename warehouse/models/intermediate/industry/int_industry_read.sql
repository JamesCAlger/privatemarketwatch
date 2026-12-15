-- Text slice I task I2 (2026-12-07): the industry of each published position. One row per position published after corrections
-- (int_row_corrected is_published, all quarters): (accession, context_id).
--
-- Named int_industry_read, not int_text_industry_read (controller ruling 2026-12-07 on the I2 question, slice C ruling 17
-- precedent): it sits on the corrected side (its population is int_row_corrected, which reaches production through the
-- correction keys), so it may not carry the int_text_ prefix that pytests/test_text_models_no_production.py guards. The guard
-- is unchanged.
--
-- Task I3 (2026-12-07): the read is int_industry_read_ungraded (task I2's body, unchanged); this model adds the grade from the
-- industry block check (int_industry_block). Every column of the read is kept as it is.
--   grade      checked: the position has an industry_text, sits in at least one industry block of check_status named_same
--              (a tied block whose positions carry one industry, the position's, and whose label or tagged member names it),
--              and in NO tied industry block of check_status names_another or several_industries. Otherwise untested. owner is
--              not written here (no row is graded owner by an agent).
--   industry_block_status  why: the deciding status over the position's industry blocks, in this order: names_another,
--              several_industries (a tied block that holds it disagrees: never checked), named_same, no_name, no_industry_text,
--              not_tied (it sits only in industry blocks that do not tie), no_industry_block (it sits in none)
--   checked_by, checked_block_id, checked_member_rule_id  for checked rows: the evidence of the deciding block. The deciding
--              block is, among the position's named_same blocks, the one with the strongest independent evidence (member_string, then label,
--              then member_rule; order changed 2026-12-08 from label first, final fix wave), then the innermost (fewest published
--              positions), then the lowest total row, then block_id.
--              checked_member_rule_id is the industry_member rule where checked_by is member_rule, so rows checked only through a
--              rule (docs/i3_industry_members.csv, owner_question) can be counted.
-- Slice 6 S2 follow-up (2026-12-14): industry_rule_id and industry_filled_rule_id come in through r.* from
-- int_industry_read_ungraded (the rules that gave the two values); nothing here changes them.
-- A check is against the filer's own subtotal: it says the rows under the heading sum to what the filer printed, not that the
-- heading names the company's industry.
with block_position as (
    select bm.accession, bm.member_context_id as context_id, b.block_id, b.row_index, b.check_status, b.named_by
        , b.member_rule_id, b.positions_published
    from {{ ref('int_block_member') }} bm
    join {{ ref('int_industry_block') }} b on b.accession = bm.accession and b.row_index = bm.row_index
    where bm.member_kind = 'position' and bm.is_published
)

, status as (
    select accession, context_id
        , case
            when bool_or(check_status = 'names_another') then 'names_another'
            when bool_or(check_status = 'several_industries') then 'several_industries'
            when bool_or(check_status = 'named_same') then 'named_same'
            when bool_or(check_status = 'no_name') then 'no_name'
            when bool_or(check_status = 'no_industry_text') then 'no_industry_text'
            else 'not_tied'
          end as industry_block_status
    from block_position
    group by 1, 2
)

, deciding as (
    select accession, context_id, block_id, named_by, member_rule_id
    from block_position
    where check_status = 'named_same'
    qualify row_number() over (
        partition by accession, context_id
        order by case named_by when 'member_string' then 1 when 'label' then 2 else 3 end, positions_published, row_index, block_id
    ) = 1
)

select
    r.*
    , case when r.industry_text is not null and s.industry_block_status = 'named_same' then 'checked' else 'untested' end as grade
    , coalesce(s.industry_block_status, 'no_industry_block') as industry_block_status
    , case when r.industry_text is not null and s.industry_block_status = 'named_same' then d.named_by end as checked_by
    , case when r.industry_text is not null and s.industry_block_status = 'named_same' then d.block_id end as checked_block_id
    , case when r.industry_text is not null and s.industry_block_status = 'named_same' and d.named_by = 'member_rule'
           then d.member_rule_id end as checked_member_rule_id
from {{ ref('int_industry_read_ungraded') }} r
left join status s on s.accession = r.accession and s.context_id = r.context_id
left join deciding d on d.accession = r.accession and d.context_id = r.context_id
