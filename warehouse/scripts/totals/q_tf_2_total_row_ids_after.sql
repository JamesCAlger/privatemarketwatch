-- Totals slice final fix wave (2026-12-01): printed-total-row finding ids after the schedule identity replaced
-- schedule_seq, against the ids before (q_tf_1 output, saved at ../scratch/2026-12-01_totals_final_fix/
-- total_row_ids_before.tsv). Counts: findings before and after, ids that changed, ids kept, schedule identities used,
-- findings that needed id_schedule_key. Read-only. Run from warehouse/.
with before as (
    select * from read_csv('../scratch/2026-12-01_totals_final_fix/total_row_ids_before.tsv', delim = '\t', header = true,
        all_varchar = true, null_padding = true, quote = '')
    where finding_id not like '--%'
)

, after as (
    select * from main.int_page_total_row_finding
)

select 'findings_before' as measure, count(*)::varchar as n from before
union all select 'findings_after', count(*)::varchar from after
union all select 'ids_kept', count(*)::varchar from after a semi join before b on b.finding_id = a.finding_id
union all select 'ids_changed_or_new', count(*)::varchar from after a anti join before b on b.finding_id = a.finding_id
union all select 'old_ids_gone', count(*)::varchar from before b anti join after a on a.finding_id = b.finding_id
union all select 'with_id_schedule_key', count(*)::varchar from after where id_schedule_key is not null
union all select 'identity ' || regexp_replace(schedule_identity, ':.*$', ':*'), count(*)::varchar from after group by 1
union all select 'same_key_groups_before_vs_after', (select count(*) from before)::varchar || ' vs '
    || (select count(*) from (select distinct cik, report_date, status, finding_key from after))::varchar
