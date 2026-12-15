-- Slice 6 S2 (2026-12-14; spec 2.8): every field of macro observation_fields appears in int_observation_field exactly once for
-- every published position (a complete grid: position x field), from the source model the macro names, and in int_observation and
-- wh_fact_observation every field has a column (under the mart's name). Returns one row per problem. Error, ceiling 0.
-- The columns are read from information_schema, so the two tables are named for dbt here (the test runs after they are built):
-- depends_on: {{ ref('int_observation') }}, {{ ref('wh_fact_observation') }}
{%- set fields = observation_fields() %}
{%- set mart_name = {'accession': 'accession_number', 'context_id': 'src_context_id', 'cost': 'cost_reported', 'shares': 'shares_held',
    'pct_of_net_assets': 'pct_of_net_assets_reported', 'spread': 'basis_spread', 'issuer': 'issuer_name_as_filed',
    'instrument_text': 'instrument_description', 'industry_text': 'industry_as_filed', 'asset_category': 'asset_category_as_read',
    'lien_position': 'lien_position_as_read', 'instrument_type': 'instrument_type_as_read', 'gics_sector': 'gics_sector_as_read',
    'gics_industry_group': 'gics_industry_group_as_read', 'gics_sub_industry': 'gics_sub_industry_as_read'} %}

with field_list as (
    select * from (values
    {%- for f in fields %}
        ('{{ f.field }}', '{{ f.source_model }}', '{{ mart_name.get(f.field, f.field) }}'){{ ',' if not loop.last }}
    {%- endfor %}
    ) t(field, source_model, mart_column)
)

, published as (
    select accession, context_id from {{ ref('int_row_corrected') }} where is_published
)

, grid as (
    select p.accession, p.context_id, f.field, f.source_model from published p cross join field_list f
)

, long as (
    select accession, context_id, field, source_model, count(*) as n
    from {{ ref('int_observation_field') }}
    group by all
)

, columns as (
    select lower(table_name) as table_name, lower(column_name) as column_name
    from information_schema.columns
    where lower(table_name) in ('int_observation', 'wh_fact_observation')
)

select 'grid cell missing from int_observation_field' as problem, g.accession, g.context_id, g.field
from grid g anti join long l on l.accession = g.accession and l.context_id = g.context_id and l.field = g.field
    and l.source_model = g.source_model
union all
select 'row outside the grid (another position, field or source model)', l.accession, l.context_id, l.field
from long l anti join grid g on g.accession = l.accession and g.context_id = l.context_id and g.field = l.field
    and g.source_model = l.source_model
union all
select 'more than one row for a position and field', accession, context_id, field from long where n > 1
union all
select 'int_observation has no column for the field', null, null, f.field
from field_list f anti join (select column_name from columns where table_name = 'int_observation') c on c.column_name = f.field
union all
select 'wh_fact_observation has no column for the field', null, null, f.field
from field_list f anti join (select column_name from columns where table_name = 'wh_fact_observation') c
    on c.column_name = f.mart_column
