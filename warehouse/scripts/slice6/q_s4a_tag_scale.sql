-- Slice 6 S4a build: on published positions whose spread is unresolved, the spread and PIK rows of int_field_corrected: are
-- value_normalised and value set, and the range of value_filed; by fund and population. Read-only.
with u as (
    select accession, context_id, cik from int_observation_field where field = 'spread' and status_class = 'unresolved'
), f as (
    select f.accession, f.context_id
         , any_value(f.value_filed) filter (where field = 'spread') as s_filed
         , any_value(f.value_normalised) filter (where field = 'spread') as s_norm
         , any_value(f.value) filter (where field = 'spread') as s_value
         , any_value(f.value) filter (where field = 'pik_rate') as p
         , any_value(f.value_filed) filter (where field = 'pik_rate') as p_filed
         , any_value(f.correction_id) filter (where field = 'pik_rate') as p_corr
         , any_value(f.correction_id) filter (where field = 'spread') as s_corr
         , any_value(f.status) filter (where field = 'pik_rate') as p_status
    from int_field_corrected f semi join u on u.accession = f.accession and u.context_id = f.context_id
    where field in ('spread', 'pik_rate') group by all
)
select u.cik, case when s_filed > 0 and p > 0 then 'spread_with_pik' when s_filed is null and p > 0 then 'pik_tag_only' else 'other' end as pop
     , count(*) as n, count(s_norm) as with_norm, count(s_value) as with_value, min(s_filed), max(s_filed), count(s_corr) as s_corr
     , count(p_corr) as p_corr, min(p), max(p), string_agg(distinct p_status, ',') as p_status
from u join f using (accession, context_id)
group by all order by 1, 2
