-- C5 fix round 1: the class codes that appear in the owner list (field, code), for the legend
select field, code, count(*) as rows_in_list from (
  select field, unnest(string_split(values_before, ' | ')) as code from int_text_class_freshness where field <> 'text' and key_is_unique
  union all select field, unnest(string_split(values_after, ' | ')) from int_text_class_freshness where field <> 'text' and key_is_unique)
group by all order by 1, 3 desc
