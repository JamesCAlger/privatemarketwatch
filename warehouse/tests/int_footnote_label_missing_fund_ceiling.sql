-- Text slice F task F1: tagged footnotes for which no printed number was read (they are not rows of int_footnote_printed), per
-- fund, at or under the fund's ceiling (var footnote_label_missing_max, keyed by cik; no key is ceiling 0). They are lettered
-- or starred notes of other tables and footnotes printed mid-paragraph. A rise is a layout the read does not know.
with ceiling as (
    select * from (values ('-', 0)
    {% for k, v in var('footnote_label_missing_max', {}).items() %}, ('{{ k }}', {{ v }}){% endfor %}
    ) t(cik, ceiling)
)
select f.cik, count(*) as footnotes, coalesce(any_value(ce.ceiling), 0) as ceiling
from {{ ref('stg_filed_footnote') }} n
join {{ ref('stg_filed_filing') }} f on f.accession = n.accession
left join {{ ref('int_footnote_printed') }} p on p.accession = n.accession and p.footnote_key = n.footnote_id
left join ceiling ce on ce.cik = f.cik
where p.footnote_key is null
group by f.cik
having count(*) > coalesce(any_value(ce.ceiling), 0)
