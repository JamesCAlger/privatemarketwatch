-- Slice 6 S2 (2026-12-14; spec 2.1, plan S2): one row per published position (int_row_corrected is_published), one column per field
-- of macro observation_fields, values only, typed (num double, date date, text varchar, bool boolean). A pure pivot of
-- int_observation_field: each column is that field's value_num, value_date or value; nothing is decided here.
-- fields_unresolved: the sorted list of the fields whose status_class is unresolved (int_observation_field, seed observation_status);
-- an empty list where none is. The only column that is not a field.
-- Test int_observation_matches_field fails when a wide value differs from the long one.
{%- set fields = observation_fields() %}

select
    l.accession
    , l.context_id
    , l.cik
    , l.report_date
    {%- for f in fields %}
    , max({{ observation_typed_value(f.value_type) }}) filter (where l.field = '{{ f.field }}') as {{ f.field }}
    {%- endfor %}
    , coalesce(list_sort(list(l.field) filter (where l.status_class = 'unresolved')), []::varchar[]) as fields_unresolved
from {{ ref('int_observation_field') }} l
group by l.accession, l.context_id, l.cik, l.report_date
