-- Text slice L task L8 (2026-11-28): the name corrections keyed by label text (store row_corrections: the correction names the label
-- text of a context, not the context), resolved through int_label.label_filed within the correction's filing. For each correction:
-- how many contexts of the filing carry that exact label text (all roles, int_label) and how many of those are positions (int_source_row
-- role position, the targets of int_correction_target route identifier_native). Read-only.
-- Outcome classes: one (exactly one context), several (more than one), none (no context carries the text).
with corr as (
    select c.correction_id, c.store, c.cik, c.accession, c.identifier, c.field
    from stg_correction c
    where c.field in ('issuer_name', 'instrument_description') and c.context_id is null and c.identifier is not null
)
, hit as (
    select c.correction_id, count(l.context_id) as label_contexts
        , count(l.context_id) filter (where s.role = 'position') as position_contexts
        , count(l.context_id) filter (where trim(l.label_filed) = trim(c.identifier) and l.label_filed <> c.identifier) as trim_only_contexts
    from corr c
    left join int_label l on l.accession = c.accession and l.label_filed = c.identifier
    left join int_source_row s on s.accession = l.accession and s.context_id = l.context_id
    group by 1
)
, hit_trim as (
    select c.correction_id, count(l.context_id) as trimmed_contexts
    from corr c
    left join int_label l on l.accession = c.accession and trim(l.label_filed) = trim(c.identifier)
    group by 1
)
, tgt as (
    select correction_id, count(*) as target_rows, any_value(key_resolution) as key_resolution, max(target_count) as target_count
    from int_correction_target group by 1
)
select c.field
    , case when h.label_contexts = 1 then 'one' when h.label_contexts > 1 then 'several' else 'none' end as by_label_all_roles
    , case when h.position_contexts = 1 then 'one' when h.position_contexts > 1 then 'several' else 'none' end as by_label_positions
    , case when t.trimmed_contexts = 1 then 'one' when t.trimmed_contexts > 1 then 'several' else 'none' end as by_trimmed_label
    , tg.key_resolution as route_used, tg.target_count
    , count(*) as corrections
from corr c
join hit h using (correction_id)
join hit_trim t using (correction_id)
join tgt tg using (correction_id)
group by all
order by all
