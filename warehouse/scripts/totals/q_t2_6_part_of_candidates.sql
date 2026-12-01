-- Task T2: part_of candidates, listed only (int_aggregate.part_of stays null; no rule sets it). A pair of rule 10
-- subtotals of one kind in the same filing where the smaller (a) has a lower fair value than the larger (b) and a's member
-- name holds every word of b's member name (words: the local name cut at capitals and digits, 'Member' dropped,
-- lowercased). This is NOT enough to call a a part of b (the brief): a name can contain another's words and total
-- something else. Per fund and kind: pairs, filings, examples. Read-only.
with s as (
    select a.cik, a.accession, a.report_date, a.context_id, a.kinds[1] as kind, a.fair_value
        , regexp_replace(regexp_replace(a.members[1], '^[a-z]+=', ''), 'Member$', '') as name
    from int_aggregate a
    where a.role_rule = 10 and a.level = 'subtotal' and a.kinds[1] <> 'none' and a.fair_value is not null
)
, w as (
    select *, list_distinct(list_filter(
            string_split(lower(regexp_replace(name, '([a-z])([A-Z0-9])', '\1 \2', 'g')), ' '), x -> x <> '')) as words
    from s
)
, pair as (
    select a.cik, a.kind, a.accession, a.report_date, a.context_id as part_context, a.name as part_name, a.fair_value as part_fv
        , b.context_id as whole_context, b.name as whole_name, b.fair_value as whole_fv
    from w a
    join w b on b.accession = a.accession and b.kind = a.kind and b.context_id <> a.context_id
        and a.fair_value < b.fair_value and a.name <> b.name
        and len(list_filter(b.words, x -> not list_contains(a.words, x))) = 0
)
select cik, kind, count(*) as pairs, count(distinct accession) as filings
    , string_agg(part_name || ' (' || cast(part_fv as varchar) || ') < ' || whole_name || ' (' || cast(whole_fv as varchar)
        || ') ' || cast(report_date as varchar), ' || ' order by report_date desc, part_name) filter (where rn <= 5) as examples
from (select *, row_number() over (partition by cik, kind order by report_date desc, part_name, whole_name) as rn from pair)
group by 1, 2
order by 1, 2
