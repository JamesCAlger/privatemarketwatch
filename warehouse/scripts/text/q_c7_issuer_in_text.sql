-- bundle text, heading path parts and cells that equal a published issuer value of any fund (case-folded)
with iss as (select distinct lower(trim(value)) v from int_name_corrected where field = 'issuer' and value is not null)
, raw as (select regexp_extract(filename, '([0-9a-f]{16})\.json', 1) uk, content::json jj from read_text('text_runs/2026-11-30_class_run1/bundles/*.json'))
, parts as (
  select uk, jj->>'$.text' t from raw
  union all select uk, unnest(string_split(p, ' > ')) from (select uk, unnest(json_extract_string(jj, '$.heading_paths[*].path')::varchar[]) p from raw)
  union all select uk, unnest(json_extract_string(jj, '$.cells_under[*]')::varchar[]) from raw
)
select parts.uk, parts.t, (select source||' '||text_printed from read_csv('text_runs/2026-11-30_class_run1/manifest.tsv',delim=chr(9),header=true,all_varchar=true,quote='') m where m.unit_key=parts.uk) unit from parts join iss on iss.v = lower(trim(parts.t))
