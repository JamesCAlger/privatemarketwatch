-- C0 section 7: the value pairs (production's value on the targeted row -> the correction's value, stg_correction.value) of the deferred class-field corrections, by field, with counts, funds, and how many target a published position. Production's value is read from stg_holdings on the correction's accession and context (production_context_id is not used: a correction with no matching production row shows '(no production row)'). add_row corrections create a row, so they have no production value on that context unless the filing already holds one.
with d as (
  select a.field, a.cik, a.accession, a.context_id, a.correction_id, a.kind
  from int_correction_application a
  where a.outcome = 'deferred' and a.field in ('asset_category', 'instrument_type', 'lien_position', 'issuer_category', 'index_classification', 'asset_class', 'exposure_type')
),
p as (select accession, context_id, is_published from int_row_corrected),
h as (select accession_number, src_context_id, asset_category, instrument_type, lien_position, index_classification, asset_class, exposure_type from stg_holdings),
j as (
  select d.field, d.cik, d.kind, p.is_published, c.value as v_to,
         case d.field when 'asset_category' then h.asset_category when 'instrument_type' then h.instrument_type when 'lien_position' then h.lien_position
              when 'issuer_category' then '(issuer_category is not in stg_holdings)' when 'index_classification' then h.index_classification when 'asset_class' then h.asset_class
              when 'exposure_type' then h.exposure_type end as v_from,
         h.accession_number is not null as has_prod
  from d join stg_correction c on c.correction_id = d.correction_id
  left join p on p.accession = d.accession and p.context_id = d.context_id
  left join h on h.accession_number = d.accession and h.src_context_id = d.context_id
)
select field, case when has_prod then coalesce(v_from, '(empty)') else '(no production row)' end as production_value, coalesce(v_to, '(empty)') as correction_value,
       count(*) corrections, count(distinct cik) funds, count(*) filter (where is_published) target_published, count(*) filter (where kind = 'add_row') add_row
from j group by all order by field, corrections desc, 2, 3
