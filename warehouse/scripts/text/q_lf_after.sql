-- Text slice L final fix wave (2026-11-28): the counts that moved, after the wave. Read-only.
select 'held_total' k, count(*)::varchar v from int_text_name_held
union all select 'held_' || constraint_name, count(*)::varchar from int_text_name_held group by constraint_name
union all select 'findings', count(*)::varchar from int_text_name_finding
union all select 'finding_' || constraint_name, count(*)::varchar from int_text_name_finding group by constraint_name
union all select 'n6_fail_' || cik || '_' || coalesce(reason, ''), count(*)::varchar from int_text_name_constraint
    where constraint_name = 'N6_debt_instrument_facts' and result = 'fail' group by all
union all select 'n3_' || result, count(*)::varchar from int_text_name_constraint where constraint_name = 'N3_page_part_source' group by all
union all select 'corrected_constraint_' || constraint_name || '_' || result, count(*)::varchar from int_name_corrected_constraint group by all
union all select 'corrected_finding_' || constraint_name || '_' || cik, count(*)::varchar || ' findings, ' || sum(positions)::varchar || ' positions'
    from int_name_corrected_finding group by all
union all select 'listing_' || unit_kind || '_' || cik || '_' || key_a, rows_in_unit::varchar || ' rows, ' || distinct_texts::varchar || ' labels'
    from int_name_corrected_listing
union all select 'name_corrected_' || status || '_' || coalesce(reason, ''), count(*)::varchar from int_name_corrected group by all
union all select 'cmp_' || field || '_' || cause, count(*)::varchar from cmp_name
    where cause in ('warehouse_whole_label_no_page_row', 'not_yet_explained', 'old_wrong') group by all
union all select 'cmp_positions', count(distinct accession || context_id)::varchar from cmp_name
order by 1
