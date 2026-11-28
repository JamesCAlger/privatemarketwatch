-- Text slice L task L8 (2026-11-28): the figures of baseline section 8 that are not in q_l8_outcomes.sql. One row per measure. Read-only.
with n as (
    select a.field, a.store, a.cik, a.outcome, a.reason, a.correction_id, a.accession, a.context_id, c.difference_kind, c.value_before, c.read_source
    from int_correction_application a
    join int_correction_name c on c.correction_id = a.correction_id and c.accession = a.accession and c.context_id = a.context_id
    where a.step = 'text'
)
select 'reproduced (agree), by field' as measure, field as k1, null as k2, count(*)::varchar as n from n where outcome = 'no_op' and reason = 'reproduced_by_read' group by field
union all
select 'applied, by field', field, null, count(*)::varchar from n where outcome = 'applied' group by field
union all
select 'not reproduced, by difference kind (applied rows with a read value)', field, difference_kind, count(*)::varchar from n where outcome = 'applied' and value_before is not null group by all
union all
select 'applied with no read value, by field', field, null, count(*)::varchar from n where outcome = 'applied' and value_before is null group by field
union all
select 'context-keyed store: reproduced of all, issuer (brief 212 of 244)', 'issuer_name'
    , count(*) filter (where outcome = 'no_op')::varchar || ' of ' || count(*)::varchar, null from n where store = 'row_corrections_by_context' and field = 'issuer_name'
union all
select 'context-keyed store: instrument with a read value (brief 132 of 134 where a cell exists)', 'instrument_description'
    , count(*) filter (where outcome = 'no_op')::varchar || ' of ' || count(*)::varchar, null from n where store = 'row_corrections_by_context' and field = 'instrument_description' and value_before is not null
union all
select 'context-keyed store: instrument with no read value', 'instrument_description', null, count(*)::varchar from n where store = 'row_corrections_by_context' and field = 'instrument_description' and value_before is null
union all
select 'corrections with several target rows (target_count > 1), name fields', field, null, count(*)::varchar
from int_correction_application where field in ('issuer_name', 'instrument_description') and target_count > 1 group by field
union all
select 'int_name_corrected rows by status', field, status, count(*)::varchar from int_name_corrected group by all
union all
select 'int_name_corrected applied rows: differs from a page value / page silent', field
    , case differs_from_page when true then 'differs_from_page' else 'page_silent' end, count(*)::varchar
from int_name_corrected where status <> 'read' group by all
union all
select 'withheld instruments (int_text_name_withheld) with a correction', null, null, count(*)::varchar
from int_text_name_withheld w
join int_correction_application a on a.accession = w.accession and a.context_id = w.context_id and a.field = 'instrument_description'
union all
select 'name corrections still deferred', null, null, count(*)::varchar
from int_correction_application where field in ('issuer_name', 'instrument_description') and outcome = 'deferred'
order by 1, 2, 3
