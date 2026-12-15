-- Slice 6 S1: values of int_class_corrected field asset_category (to filter loan rows).
select field, value, count(*) from main.int_class_corrected where field = 'asset_category' group by all order by 3 desc
