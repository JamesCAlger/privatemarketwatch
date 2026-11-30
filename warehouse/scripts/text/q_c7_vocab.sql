with v as (select * from read_csv('scripts/text/class_vocabulary.csv', header=true, all_varchar=true))
select 'lines' k, count(*)::varchar v from v
union all select 'distinct cik/source/text', count(*)::varchar from (select distinct cik, source, text from v)
union all select 'src '||source, count(*)::varchar from v group by source
union all select 'cik '||cik, count(*)::varchar from v group by cik
union all select 'unsure_other='||coalesce(unsure_other,'(null)'), count(*)::varchar from v group by unsure_other
union all select 'under_category set', count(*)::varchar from v where under_category<>''
union all select 'dates set', count(*)::varchar from v where valid_from<>'' or valid_to<>''
union all select 'states_no_class '||states_no_class, count(*)::varchar from v group by states_no_class
union all select 'issuer_kind '||coalesce(issuer_kind,'null'), count(*)::varchar from v group by issuer_kind
