-- Text slice L task L8 (2026-11-28), first look: every name correction target (issuer_name, instrument_description) against the
-- name read of its context: the read value, its source, whether the read withholds the instrument, and the difference class of the
-- corrected value against the read value (same rules as macro name_difference). Read-only; run before the models exist.
with mark as (
    select pattern from page_name_mark_pattern where pattern_id = 'footnote_digit_mark_trailing'
)
, tgt as (
    select t.correction_id, t.store, t.cik, t.accession, t.context_id, t.key_resolution, t.target_count
        , case t.field when 'issuer_name' then 'issuer' else 'instrument_text' end as part
        , trim(regexp_replace(regexp_replace(c.value, (select pattern from mark), '', 'g'), '\s+', ' ', 'g')) as cv
        , c.value is null or trim(c.value) = '' as is_withdrawal
    from int_correction_target t
    join stg_correction c using (correction_id)
    where t.field in ('issuer_name', 'instrument_description')
)
, j as (
    select g.*, r.value as rv, r.source as rsource
        , w.accession is not null as withheld
        , pr.accession is not null as is_position
    from tgt g
    left join int_text_name_read r on r.accession = g.accession and r.context_id = g.context_id and r.part = g.part and r.level is null
    left join int_text_name_withheld w on w.accession = g.accession and w.context_id = g.context_id and g.part = 'instrument_text'
    left join int_row_corrected pr on pr.accession = g.accession and pr.context_id = g.context_id
)
select cik, store, part
    , case when context_id is null then 'no_target'
           when not is_position then 'not_position'
           when is_withdrawal then 'withdrawal'
           when rv is null and withheld then 'read_withheld'
           when rv is null then 'read_none'
           when rv = cv then 'agree'
           when lower(rv) = lower(cv) then 'case_only'
           when lower(regexp_replace(rv, '[^\p{L}\p{N}]', '', 'g')) = lower(regexp_replace(cv, '[^\p{L}\p{N}]', '', 'g')) then 'punctuation_only'
           else 'different' end as cls
    , count(*) as n
from j
group by all order by all
