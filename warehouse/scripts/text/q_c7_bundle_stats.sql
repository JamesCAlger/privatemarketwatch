with m as (select * from read_csv('text_runs/2026-11-30_class_run1/manifest.tsv', delim='\t', header=true, all_varchar=true, quote=''))
, b as (select m.*, bundle_chars::int c, json_extract_string(j.jj, '$.source_kind') sk,
   json_array_length(j.jj->'$.heading_paths') np, json_array_length(j.jj->'$.cells_under') nc
   from m join (select regexp_extract(filename, '([0-9a-f]{16})\.json', 1) uk, content::json jj from read_text('text_runs/2026-11-30_class_run1/bundles/*.json')) j on j.uk=m.unit_key)
select 'total' k, count(*)::varchar a, min(c)::varchar b, median(c)::varchar c, max(c)::varchar d from b
union all select 'cik/source '||cik||' '||source, count(*)::varchar, min(c)::varchar, median(c)::varchar, max(c)::varchar from b group by cik, source
union all select 'cells with no path', count(*)::varchar, '','','' from b where source='instrument_text' and np=0
union all select 'headings with no cells', count(*)::varchar, '','','' from b where source='heading' and nc=0
union all select 'zero positions', count(*)::varchar, '','','' from b where positions='0'
order by 1
