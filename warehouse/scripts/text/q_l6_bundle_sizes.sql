-- Text slice L task L6: the size of each name bundle (characters of bundle_json; about 3.5 characters a token). Read-only.
select unit_key, cik[7:10] as fund_end, bundle_chars, json_array_length(json_extract(bundle_json, '$.labels')) as labels,
  json_array_length(json_extract(bundle_json, '$.must_not_fit')) as negatives, json_array_length(json_extract(bundle_json, '$.fund_rules')) as rules
from int_text_name_bundle order by bundle_chars desc;
