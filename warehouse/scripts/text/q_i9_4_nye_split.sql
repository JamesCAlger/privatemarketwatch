-- Text slice I task I9 fix round 1 (2026-12-07): the not_yet_explained rows of cmp_industry grouped by fund, field and
-- production's industry text, with the rule's draft source and the text's GICS status (why no label signal holds: a case-folded
-- draft is never a label signal; an unmapped text has no rule). Read-only.
select cik, field, production_industry, gics_status, draft_source, production_gics_path_basis, count(*) as positions
from main.cmp_industry
where cause = 'not_yet_explained'
group by all
order by cik, field, positions desc
