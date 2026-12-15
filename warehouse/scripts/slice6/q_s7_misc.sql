-- Slice 6 S7 (2026-12-15): facts behind three treatments. (1) baseline_int_repeated_commitment_value: its rows published or not on
-- the final value (int_observation). (2) baseline_int_filing_refused: the refused fund-dates and whether the warehouse publishes
-- positions there. (3) baseline_int_text_rate_constraint_dropped: each dropped reading (position and field) against the held values of
-- int_text_rate_held (the rows of int_text_rate_finding), by field. Read-only.
select 'repeated_commitment' as what, cast(exists (select 1 from main.int_observation o where o.accession = r.accession and o.context_id = r.context_id) as varchar) as detail
    , count(*) as n
from main.int_repeated_commitment_value r where r.is_repeated_commitment_value group by 1, 2
union all
select 'filing_refused', s.cik || ' ' || cast(s.report_date as varchar) || ' ' || s.refusal_reason || ' published_positions='
       || cast((select count(*) from main.int_observation o where o.cik = s.cik and o.report_date = s.report_date) as varchar), 1
from main.int_filing_selected s where s.refusal_reason is not null
union all
select 'dropped_' || d.field, 'held_same_position=' || cast(exists (select 1 from main.int_text_rate_held h where h.accession = d.accession
        and h.context_id = d.context_id and h.rule_id is not null) as varchar)
        || ' held_fields=' || coalesce((select string_agg(distinct h.field, ',') from main.int_text_rate_held h where h.accession = d.accession
        and h.context_id = d.context_id), '-'), count(*)
from (
    select accession, context_id, 'spread_cash' as field from main.int_text_rate_read where spread_cash_status like 'constraint%'
    union all select accession, context_id, 'pik_spread' from main.int_text_rate_read where pik_spread_status like 'constraint%'
    union all select accession, context_id, 'floor' from main.int_text_rate_read where floor_status like 'constraint%'
    union all select accession, context_id, 'all_in_rate' from main.int_text_rate_read where all_in_rate_status like 'constraint%'
) d group by 1, 2
order by 1, 2
