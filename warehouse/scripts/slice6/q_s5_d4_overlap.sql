-- Slice 6 S5 (2026-12-14): where the absent-spread group D4 (spread_nothing_printed, not in the ledger) sits on the all-in side: the
-- interest_rate group of the same position, or the reason of an unresolved interest rate. Shows whether D4 is covered by C3a as the
-- seed's ledger_note says. Read-only.
select d.cik, coalesce(g.group_id, 'rate ' || r.reason_id, 'rate has a value') as all_in_side, count(*) as positions
from main.int_absent_rate_group d
left join main.int_absent_rate_group g
    on g.accession = d.accession and g.context_id = d.context_id and g.field = 'interest_rate'
left join main.int_unresolved_reason r
    on r.accession = d.accession and r.context_id = d.context_id and r.field = 'interest_rate'
where d.field = 'spread' and d.group_id = 'spread_nothing_printed'
group by all
order by 1, 2
