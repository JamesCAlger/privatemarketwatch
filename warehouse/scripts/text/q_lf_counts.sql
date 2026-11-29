-- Text slice L final fix wave (2026-11-28): copied from the final review's query f1_spot.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
select 'held_total' k, count(*)::varchar v from int_text_name_held
union all select 'held_'||constraint_name, count(*)::varchar from int_text_name_held group by constraint_name
union all select 'findings', count(*)::varchar from int_text_name_finding
union all select 'finding_'||constraint_name, count(*)::varchar from int_text_name_finding group by constraint_name
union all select 'withheld_'||cik, count(*)::varchar from int_text_name_withheld group by cik
union all select 'withheld_published', count(*)::varchar from int_text_name_withheld where is_published
union all select 'refused_'||cik, count(*)::varchar from int_page_name_cell where instrument_cut='refused' group by cik
union all select 'unparsed_pub_'||cik||'_'||coalesce(unparsed_reason,''), count(*)::varchar from int_label_outcome where is_published and outcome='unparsed' group by all
union all select 'corr_'||field||'_'||outcome_key, count(*)::varchar from int_correction_name group by all
union all select 'cmp_'||cause, count(*)::varchar from cmp_name where cause in ('old_wrong','not_yet_explained','malformed_label','production_cuts_where_page_rule_refuses') group by cause
union all select 'cmp_positions', count(distinct accession||context_id)::varchar from cmp_name
union all select 'cmp_refuse_positions', count(distinct accession||context_id)::varchar from cmp_name where cause='production_cuts_where_page_rule_refuses'
union all select 'cmp_old_wrong_'||cik, count(*)::varchar from cmp_name where cause='old_wrong' group by cik
union all select 'constraint_'||constraint_name||'_'||result, count(*)::varchar from int_text_name_constraint where constraint_name in ('N1','N2','N3') or constraint_name like 'N1_%' or constraint_name like 'N2_%' or constraint_name like 'N3_%' group by all
order by 1
