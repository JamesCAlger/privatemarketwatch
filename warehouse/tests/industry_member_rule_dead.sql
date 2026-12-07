-- Text slice I task I1: an industry_member rule is dead when its fund files it on no industry block in the rule's dates.
-- Task I3 (2026-12-07, I1 review): the test checks the (member, industry) PAIR, not the member alone: the rule is alive only where
-- an industry block of its fund in the rule's dates (int_industry_block) carries the member AND holds a published position whose
-- industry_text has the rule's industry_key as its page key (industry_keys). A rule whose member is filed but always over
-- another heading in its dates is dead too. It does not check that the dates end where the pair was last seen
-- (scripts/text/q_i3_4_member_rule_dates.sql measures that). Ceiling 0, error.
select r.rule_id, r.cik, r.member, r.industry_key, r.valid_from, r.valid_to
from {{ ref('int_industry_member_rule') }} r
where not exists (
    select 1
    from {{ ref('int_industry_block') }} b
    where b.cik = r.cik and b.member = r.member and list_contains(b.industry_keys, r.industry_key)
      and {{ industry_rule_in_force('r', 'b.report_date') }}
)
