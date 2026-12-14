-- Slice 6 S7 (2026-12-15): coverage proofs for the reader-coverage and value-doubt warning tests other than the normalised unresolved
-- ones. Each line: the test, its rows (the test's own condition, restated), the rows found in the named ledger finding's rows, and
-- covered (all of them). The finding's rows are its upstream row list restricted to what the finding groups (no finding model has
-- a row list of its own for the older sources). Read-only.
with
-- int_source_row_unresolved: role unresolved; finding int_unresolved_row_finding over int_unresolved_row_detail
sru as (select accession, context_id from main.int_source_row where role = 'unresolved')
-- int_label_head_cut_over_cut: test condition restated (published label whose page issuer equals the cut brand heading + issuer)
, hco as (
    select o.accession, o.context_id
    from main.int_label_outcome o
    join main.int_label_part h on h.accession = o.accession and h.context_id = o.context_id and h.part = 'heading_text' and h.level = 0
    join main.int_label_part i on i.accession = o.accession and i.context_id = o.context_id and i.part = 'issuer'
    join main.int_page_name_cell c on c.accession = o.accession and c.context_id = o.context_id
    where o.is_published and lower(replace(c.issuer_text, ' ', '')) = lower(replace(h.text || i.text, ' ', ''))
)
-- int_label_unparsed: published after corrections, outcome unparsed
, lun as (
    select o.accession, o.context_id from main.int_label_outcome o
    join main.int_row_corrected r on r.accession = o.accession and r.context_id = o.context_id and r.is_published
    where o.outcome = 'unparsed'
)
-- int_text_rate_constraint_fail: verdict fail; finding int_text_rate_finding keeps a failure only where a rule id names it
, rcf as (select accession, context_id, rule_ids from main.int_text_rate_constraint where verdict = 'fail')
-- int_text_rate_constraint_dropped: a reading held by constraints 1 to 3 (int_text_rate_read status constraint*)
, rcd as (
    select accession, context_id from main.int_text_rate_read
    where spread_cash_status like 'constraint%' or pik_spread_status like 'constraint%' or floor_status like 'constraint%'
       or all_in_rate_status like 'constraint%'
)
, name_held as (select distinct accession, context_id, constraint_name, reason from main.int_text_name_held)
select 'int_source_row_unresolved' as test, 'int_unresolved_row_finding' as finding, count(*) as test_rows
    , count(*) filter (where exists (select 1 from main.int_unresolved_row_detail d where d.accession = s.accession and d.context_id = s.context_id)) as in_finding
from sru s
union all
select 'int_label_head_cut_over_cut', 'int_text_name_finding (int_text_name_held, any constraint)', count(*)
    , count(*) filter (where exists (select 1 from name_held n where n.accession = h.accession and n.context_id = h.context_id))
from hco h
union all
select 'int_label_head_cut_over_cut', 'int_text_name_finding N9 reason over_cut', count(*)
    , count(*) filter (where exists (select 1 from name_held n where n.accession = h.accession and n.context_id = h.context_id
                                     and n.constraint_name = 'N9_head_is_headings' and n.reason like '%over_cut%'))
from hco h
union all
select 'int_label_unparsed', 'int_text_name_finding (int_text_name_held, any constraint)', count(*)
    , count(*) filter (where exists (select 1 from name_held n where n.accession = l.accession and n.context_id = l.context_id))
from lun l
union all
select 'int_label_unparsed', 'int_name_corrected_finding (int_name_corrected_constraint fail)', count(*)
    , count(*) filter (where exists (select 1 from main.int_name_corrected_constraint n where n.result = 'fail'
                                     and n.accession = l.accession and n.context_id = l.context_id))
from lun l
union all
select 'int_text_rate_constraint_fail', 'int_text_rate_finding (a rule id names the failure)', count(*)
    , count(*) filter (where len(list_filter(rule_ids, x -> x is not null)) > 0)
from rcf
union all
select 'int_text_rate_constraint_dropped', 'int_text_rate_finding (int_text_rate_held)', count(*)
    , count(*) filter (where exists (select 1 from main.int_text_rate_held h where h.accession = d.accession and h.context_id = d.context_id
                                     and h.rule_id is not null))
from rcd d
union all
select 'int_page_total_row_context_' || status, 'int_page_total_row_finding (same status, printed_rows)', count(*)
    , (select coalesce(sum(printed_rows), 0) from main.int_page_total_row_finding f where f.status = t.status)
from main.int_page_total_row t where status in ('context_unresolved', 'context_not_aggregate') group by status
order by 1, 2
