-- Every status a footnote_status rule names is a status of seed footnote_status. Returns the offenders.
select r.rule_id, r.cik, u.status_code
from {{ ref('int_footnote_rule') }} r, unnest(r.statuses) as u (status_code)
where u.status_code not in (select status_code from {{ ref('footnote_status') }})
