-- Text slice L task L3 fix round 3: published labels of the two whole-or-dash funds (cores) that hold two or more ' - ', and
-- whether cutting at the FIRST or at the LAST separator, with the page rule's guard (instrument words on the tail, tail not a
-- name), gives different cuts. The words and the name pattern are copied from scripts/text/label_source_rules_to_wrappers.py
-- (CUT_WORDS, TAIL_IS_NAME). Read-only.
with c as (
    select r.cik, r.core, string_split(r.core, ' - ') as p
    from int_label_read r join int_label_outcome o using (accession, context_id)
    where o.is_published and r.status = 'fund' and r.cik in ('0001803498', '0001838126')
)
, k as (
    select cik, core, p
        , p[1] as first_head, trim(substr(core, length(p[1]) + 4)) as first_tail
        , trim(substr(core, 1, length(core) - length(p[len(p)]) - 3)) as last_head, trim(p[len(p)]) as last_tail
    from c where len(p) >= 3
)
, g as (
    select *
        , first_head <> '' and first_tail <> ''
          and regexp_matches(first_tail, '(?i)\b(?:class|units?|common|preferred|notes?|subordinated|interests?|shares?|stock|series|equity|warrants?)\b')
          and not regexp_matches(first_tail, '(?i)(?:\b(?:inc|llc|ltd|limited|corp|corporation|company|plc|l\.?p)\.?$|^[^(]*\))') as first_cuts
        , last_head <> '' and last_tail <> ''
          and regexp_matches(last_tail, '(?i)\b(?:class|units?|common|preferred|notes?|subordinated|interests?|shares?|stock|series|equity|warrants?)\b')
          and not regexp_matches(last_tail, '(?i)(?:\b(?:inc|llc|ltd|limited|corp|corporation|company|plc|l\.?p)\.?$|^[^(]*\))') as last_cuts
    from k
)
select right(cik, 4) || ' labels with two or more separators ' || count(*)
    || ' first and last give different cuts ' || count(*) filter (where first_cuts is distinct from last_cuts or (first_cuts and last_cuts and first_head <> last_head))
    || ' example ' || any_value(core) as r
from g group by cik order by cik
