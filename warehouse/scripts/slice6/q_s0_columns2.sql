select table_name, string_agg(column_name, ', ' order by ordinal_position) as cols
from information_schema.columns
where table_schema = 'main' and table_name in ('fact_observation','stg_filed_fact','dim_position','int_context_feature')
group by 1 order by 1
