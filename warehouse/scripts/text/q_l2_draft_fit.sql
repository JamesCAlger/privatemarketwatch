-- Text slice L task L2, 2026-11-27 (draft, used while writing the patterns): per fund, quarter and draft pattern, how
-- many published labels the pattern fits in full. Patterns are inline here; the final ones are the rules in the
-- wrapper copies (q_l2_rule_fit.sql reads those). Read-only.
with aff as (select '(?:(?:non-|no-)?controlled[ /-]*(?:non-|no-)?affiliat(?:ed|es)(?: issuer| user)?|(?:non-|no-)?affiliated (?:issuer|user))' as a)
, cand as (
    select '0001287750' as cik, 'ares_comma' as fmt, '(?i)(?P<issuer>.+?),\s*(?P<instrument_text>[^,|]*(?:loan|notes?|units?|stock|shares?|interests?|warrants?|equity|certificates?|bonds?|debentures?|membership|preferred|common|partnership|participation rights)[^,|]*?)(?:\s+(?P<row_number>\d{1,2}))?' as p
    union all select '0001287750', 'ares_pipe', '(?i)(?P<issuer>[^|]+?)\s*\|\s*(?P<instrument_text>[^|]+?)(?:\s+(?P<row_number>\d{1,2}))?(?:\s*\|\s*(?P<affiliation_marker>' || a || '))?' from aff
    union all select '0001812554', 'bo_comma', '(?i)(?P<issuer>.+?)\s*,\s*(?P<instrument_text>(?:firs?t?[\s-]lien|second[\s-]lien|senior secured|unsecured notes?|subordinated|perpetual preferred|senior (?:[a-d] )?preferred|series [a-z0-9-]+ (?:convertible )?(?:preferred|common)|preferred|class [a-z0-9-]+|common|lp interest|l\.p\. interest|llc interest|limited partner interest|specialty finance|warrants?|partnership units|extended series [a-z0-9-]+ warrants)\b[^,|]*?)(?:\s*,?\s*(?P<row_number>\d{1,2}))?'
    union all select '0001812554', 'bo_pipe', '(?i)(?P<issuer>[^|]+?)\s*\|\s*(?P<instrument_text>[^|]+?)(?:\s+(?P<row_number>\d{1,2}))?(?:\s*\|\s*(?P<affiliation_marker>' || a || '))?' from aff
    union all select '0001803498', 'whole_or_dash', '(?i)(?P<issuer>.+?)(?:\s+-\s+(?P<instrument_text>.+?))?(?:\s+(?P<row_number>\d{1,2}))?(?:\s*\|\s*(?P<affiliation_marker>' || a || '))?' from aff
    union all select '0001838126', 'whole_or_dash', '(?i)(?P<issuer>.+?)(?:\s+-\s+(?P<instrument_text>.+?))?(?:\s+(?P<row_number>\d{1,2}))?(?:\s*\|\s*(?P<affiliation_marker>' || a || '))?' from aff
    union all select '0001837532', 'apollo', '(?i)(?P<head>.+?)(?:\s+(?P<marker>(?:Investment|Security)\s+Type|Type))?\s+(?P<instrument_text>(?:(?:First|Frist|Second)\s+Li(?:en|ne)\s+Secured\s+Debt|Unsecured\s+Debt|Subordinated\s+Debt|Secured\s+Debt|Common\s+Equity|Preferred\s+Equity|First\s+Lien).*?)(?:\s+(?P<rate_text>Interest\s+Rate\s.*?))?(?:\s+(?P<maturity_text>Maturity\s+Date\s.*))?'
)
select right(l.cik, 4) || ' ' || c.fmt || ' ' || l.report_date || ' labels ' || count(*) || ' fit ' || count(*) filter (where regexp_full_match(l.label, c.p)) as r
from int_label l
join int_page_position pp on pp.accession = l.accession and pp.context_id = l.context_id and pp.is_published
join cand c on c.cik = l.cik
group by l.cik, c.fmt, l.report_date order by l.cik, c.fmt, l.report_date
