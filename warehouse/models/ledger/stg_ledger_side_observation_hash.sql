-- Slice 6 S10c (2026-12-15): the recorded list of side-observation line hashes, ledger/side_observation_hashes.txt (var
-- ledger_side_observation_hashes_file), one hash per line in the order the lines were recorded. Written only by
-- ledger/record_observation.py. seq is the line number (1 = first recorded). An absent or empty file gives no row.
{%- set hashes = var('ledger_side_observation_hashes_file') -%}
{%- set n_hashes = 0 -%}
{%- if execute -%}
    {%- set found = run_query("select count(*) from glob('" ~ hashes ~ "')") -%}
    {%- set n_hashes = found.columns[0].values()[0] -%}
{%- endif %}
{% if n_hashes > 0 %}
select
    trim(line_id) as line_id
    , row_number() over () as seq
from read_csv('{{ hashes }}', header = false, columns = {'line_id': 'VARCHAR'})
where trim(coalesce(line_id, '')) <> ''
{% else %}
select cast(null as varchar) as line_id, cast(null as bigint) as seq
where false
{% endif %}
