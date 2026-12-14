-- Slice 6 S4a build: what the two spread reading rules give, per model, fund, decision and reason, with positions on each fund's latest
-- published report date and their fair value there (USD m). The pin of tests/int_spread_reading_rule_pinned.sql is the decided part.
-- Read-only.
with last as (
    select cik, max(report_date) as last_date from int_row_corrected where is_published group by all
), fv as (
    select accession, context_id, value as fv from int_field_classed where field = 'fair_value'
), r as (
    select 'int_spread_printed_total' as model, cik, report_date, accession, context_id, decision, reason from int_spread_printed_total
    union all
    select 'int_spread_pik_only_absent', cik, report_date, accession, context_id, 'absent', reason from int_spread_pik_only_absent
)
select r.model, r.cik, r.decision, r.reason, count(*) as positions
     , count(*) filter (where r.report_date = l.last_date) as latest_positions
     , round(sum(f.fv) filter (where r.report_date = l.last_date) / 1e6, 1) as latest_fv_musd
from r join last l using (cik) left join fv f using (accession, context_id)
group by all
order by 1, 2, 3, 4
