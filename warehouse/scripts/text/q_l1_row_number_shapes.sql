-- Text slice L task L1, 2026-11-27: how labels end in digits, per fund: the character before the final 1-2 digit run,
-- on the label with its affiliation segment (a pipe segment naming an affiliation) cut off. Every context with a label.
-- Read-only.
with l as (
    select f.accession, f.context_id, s.cik, f.identifier_label as label
    from int_context_feature f join stg_filed_filing s using (accession)
    where f.identifier_label is not null
)
, c as (
    select cik, label
        , regexp_replace(label, '(?i)\s*\|\s*((non-|no-)?controlled[ /-]*(non-|no-)?affiliat(ed|es)( (issuer|user))?|(non-|no-)?affiliated (issuer|user)).*$', '') as pre
    from l
)
, t as (
    select cik, label, pre
        , regexp_extract(pre, '(^|[^0-9])(\d{1,2})$', 2) as num
        , regexp_extract(pre, '(^|[^0-9])(\d{1,2})$', 1) as before_char
    from c
)
select cik
    , case when num = '' then 'no trailing 1-2 digits' when before_char = ' ' then 'space' when before_char = '.' then 'period'
           when before_char = '' then 'whole label' else 'other: ' || before_char end as kind
    , count(*) as labels
    , any_value(right(pre, 40)) as example
from t group by 1, 2 order by 1, 3 desc
