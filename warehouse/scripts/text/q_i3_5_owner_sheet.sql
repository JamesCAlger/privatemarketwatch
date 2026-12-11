-- Slice I task I3 part C: the owner sheet docs/i3_industry_members.csv (written by scripts/text/i3_export_sheet.py). One row per
-- industry_member rule (int_industry_member_rule): fund, member, the printed industry it is mapped to, dates, and what it decides
-- on the build: industry blocks named through it (int_industry_block named_by member_rule with this rule), of which tied, and
-- published positions graded checked through it (int_industry_read checked_member_rule_id; a position checked by a label or by
-- the member's string elsewhere is not counted here).
-- owner_question: the reasons, joined by '; ', why the member may not plainly name the target (empty: none found). Computed:
--   member_word_not_in_target       the member's name key (as macro industry_member_name_key) is not contained in the target's
--                                   name key (letters and digits, "and" removed; short bracketed marks removed as
--                                   page_heading_key does): Energy over Electricity, an older industry name after a rename
--   member_word_in_other_industry   the member's name key is contained in the name key of another industry the fund prints in
--                                   the rule's quarters (a generic sector member over one of several sibling industries:
--                                   Insurance over "Life Insurance" while "Non-life Insurance" is printed)
--   member_over_several_industries  in one quarter of the rule's dates the member is filed on industry blocks over two or more
--                                   printed industries (Blue Owl's Automotive member over "Automotive" and "Automotive services")
-- These are string tests that point the owner at a row; they do not decide that a rule is wrong. A row without a reason is not
-- thereby right.
with rule as (
    select rule_id, cik, member, industry_key, industry_printed, valid_from, valid_to
        , regexp_replace(lower(regexp_replace(regexp_replace(split_part(member, ':', 2), 'Member$', ''), 'Sector$', '')),
            '[^a-z0-9]|and', '', 'g') as member_name_key
        , regexp_replace(regexp_replace(lower(industry_printed), '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[^a-z0-9]|and', '', 'g')
            as target_name_key
    from int_industry_member_rule
)

, printed as (
    -- the industries the fund prints, per quarter
    select distinct cik, report_date, industry_text
        , regexp_replace(regexp_replace(lower(industry_text), '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[^a-z0-9]|and', '', 'g')
            as name_key
    from int_industry_read
    where industry_text is not null
)

, sibling as (
    select r.rule_id, string_agg(distinct p.industry_text, ' | ' order by p.industry_text) as other_industries
    from rule r
    join printed p
        on p.cik = r.cik and (r.valid_from is null or p.report_date >= r.valid_from)
        and (r.valid_to is null or p.report_date <= r.valid_to)
        and p.name_key <> r.target_name_key and contains(p.name_key, r.member_name_key)
    group by 1
)

, member_quarter as (
    select r.rule_id, b.report_date, count(distinct k.industry_key) as industries
        , string_agg(distinct k.industry_key, ' | ' order by k.industry_key) as industry_keys
    from rule r
    join int_industry_block b
        on b.cik = r.cik and b.member = r.member and (r.valid_from is null or b.report_date >= r.valid_from)
        and (r.valid_to is null or b.report_date <= r.valid_to)
    cross join unnest(b.industry_keys) as k(industry_key)
    group by 1, 2
)

, several as (
    select rule_id, count(*) as quarters, min(report_date) as first_quarter, any_value(industry_keys) as example_keys
    from member_quarter
    where industries > 1
    group by 1
)

, block as (
    select member_rule_id as rule_id, count(*) as blocks_named, count(*) filter (where check_status = 'named_same') as blocks_named_tied
    from int_industry_block
    where named_by = 'member_rule'
    group by 1
)

, checked as (
    select checked_member_rule_id as rule_id, count(*) as positions_checked
    from int_industry_read
    where checked_member_rule_id is not null
    group by 1
)

select r.cik, r.member, r.industry_printed, r.industry_key, r.valid_from, r.valid_to, r.rule_id
    , coalesce(b.blocks_named, 0) as blocks_named
    , coalesce(b.blocks_named_tied, 0) as blocks_named_tied
    , coalesce(c.positions_checked, 0) as positions_checked_through_rule
    , concat_ws('; '
        , case when not contains(r.target_name_key, r.member_name_key) then 'member_word_not_in_target' end
        , case when s.rule_id is not null then 'member_word_in_other_industry (' || s.other_industries || ')' end
        , case when v.rule_id is not null then 'member_over_several_industries (' || cast(v.quarters as varchar)
            || ' quarters from ' || cast(v.first_quarter as varchar) || ': ' || v.example_keys || ')' end) as owner_question
from rule r
left join block b on b.rule_id = r.rule_id
left join checked c on c.rule_id = r.rule_id
left join sibling s on s.rule_id = r.rule_id
left join several v on v.rule_id = r.rule_id
order by r.cik, r.member, r.valid_from
