-- Every pattern of seed stated_share_pattern is a valid regular expression with at least one capture group (a pattern that
-- does not compile fails this query; one without a group returns here).
select pattern_id, pattern
from {{ ref('stated_share_pattern') }}
where regexp_matches('x', pattern) is null or position('(' in replace(pattern, '\\(', '')) = 0
