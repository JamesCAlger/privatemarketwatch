-- Final fix wave (ruling 47): columns of the C9 candidate model and of the corrected and normalised field models, to see whether any
-- existing column carries the normalisation action of a row's PIK value.
select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_name in ('int_class_value_candidate', 'int_field_corrected', 'int_field_normalised', 'int_rate_normalised')
group by table_name
