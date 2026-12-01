-- Totals slice T12, final counts: the seeded trial of T7 (int_block_seeded_trial): cases, case kinds, rows (expected
-- or changed blocks), rows as expected, and the not_tied rows among them. Read-only. Run from warehouse/.
select 'cases' as part, null as k, count(*) as n from main.stg_totals_seeded_error
union all
select 'case_kind', kind, count(*) from main.stg_totals_seeded_error group by kind
union all
select 'trial_rows', null, count(*) from main.int_block_seeded_trial
union all
select 'trial_rows_as_expected', null, count(*) filter (where as_expected) from main.int_block_seeded_trial
union all
select 'trial_cases', null, count(distinct case_id) from main.int_block_seeded_trial
order by part, k
