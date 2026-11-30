-- T4 diagnostic (design): for printed total rows of status aggregate, per fund and kinds, how often a member's local
-- name (prefix and a trailing 'Member' dropped, letters and digits only, lower case) equals the letters-and-digits key of
-- some heading above the row in the same schedule, and at which heading level. Read-only. Run from warehouse/.
with t as (
    select t.cik, t.accession, t.schedule_seq, t.row_index, array_to_string(t.kinds, ',') as kinds, t.members, t.label_kind
    from int_page_total_row t
    where t.status = 'aggregate'
)
, m as (
    select t.*, unnest(t.members) as mem from t
)
, mk as (
    select *, split_part(mem, '=', 1) as mkind
        , regexp_replace(lower(regexp_replace(split_part(mem, '=', 2), 'Member$', '')), '[^a-z0-9]', '', 'g') as mkey
    from m
)
, h as (
    select accession, schedule_seq, row_index, level, regexp_replace(lower(text), '[^a-z0-9]', '', 'g') as hkey
    from int_page_heading
)
, hit as (
    select mk.cik, mk.kinds, mk.mkind, mk.accession, mk.row_index, mk.mkey
        , (select max(h.level) from h where h.accession = mk.accession and h.schedule_seq = mk.schedule_seq
             and h.row_index < mk.row_index and h.hkey = mk.mkey) as hit_level
    from mk
)
select cik, kinds, mkind, count(*) as members, count(hit_level) as matched
    , string_agg(distinct cast(hit_level as varchar), ',') as levels
    , min(mkey) filter (where hit_level is null) as example_unmatched
from hit
group by 1, 2, 3
order by 1, 2, 3
