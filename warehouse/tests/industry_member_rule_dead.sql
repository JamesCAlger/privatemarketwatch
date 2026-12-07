-- Text slice I task I1: every industry_member rule's member is filed on the total context of at least one industry block
-- (int_block_check innermost_kind industry) of its fund in the rule's dates. A dead rule is a member with a typo or a member
-- the fund no longer files. It does not check the heading above the block: that is the industry block check (task I3).
-- Ceiling 0, error.
select r.rule_id, r.cik, r.member, r.valid_from, r.valid_to
from {{ ref('int_industry_member_rule') }} r
where not exists (
    select 1
    from {{ ref('int_block_check') }} b
    join {{ ref('stg_filed_context_member') }} m on m.accession = b.accession and m.context_id = b.context_id
    where b.innermost_kind = 'industry' and b.cik = r.cik and m.member = r.member
      and {{ industry_rule_in_force('r', 'b.report_date') }}
)
