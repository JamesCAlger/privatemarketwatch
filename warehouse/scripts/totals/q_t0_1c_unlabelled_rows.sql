-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_1c_unlabelled_rows.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 1, unlabelled total rows by axis set
-- Rule set: A (fitted before any sum)
-- Read-only: select only, no write.
-- BASE (shared by q_t_1*, q_t_2*, q_t_5*, q_t_6b): printed total rows and their blocks, rule R1 and rule R2.
-- Scope: each fund's latest two selected filings with positions, plus 2026-03-31 (q_t_1a).
-- Total-row candidate: a row of a schedule table (int_page_schedule) that carries a visible fair-value fact
--   (us-gaap InvestmentOwnedAtFairValue placement, not in_hidden) and is not the printed row of any position
--   (int_page_position one_row, or int_name_corrected_page_cell). kind: label_total (first non-empty cell starts
--   'total'); else aggregate_role (a fair-value context on the row has role aggregate); else no_identifier (a context with
--   no identifier member, role not_schedule rule 1); else other (unresolved / anything else; not used as a total).
-- Level (label text, the q_c0_5a patterns in their order): class (class word), affiliation, grand, other_total;
--   non-total labels: unlabelled.
-- Rule R1 (fixed before any sum was seen): for a level other than grand, the block opens at the nearest heading row
--   above the total in the same schedule (int_page_heading, same accession and schedule_seq) that is not a continuation
--   and whose norm_text equals the total's label with the leading word 'total' removed, normalised the same way
--   (macro page_heading_key). No such heading: membership undetermined. For level grand: every position in the same
--   schedule above the total row.
-- Rule R2 (second rule, stated before it was run): the block opens at the previous total-candidate row of kind
--   label_total in the same schedule (or the schedule start).
-- Members: positions after corrections (int_row_corrected, published or not) whose printed row lies strictly between the
--   block's opening row and the total row, in the same schedule. Fair value: int_field_corrected fair_value, value
--   counted only when status is normalised or corrected.
-- Printing unit: 10^scale times 10^-(digits after the decimal point of the displayed text) of the total's fact.
with acc as (
  select accession, cik, report_date from (
    select cik, report_date, accession, dense_rank() over (partition by cik order by report_date desc) rk
    from (select distinct cik, report_date, accession from int_row_corrected)
  ) where rk <= 2 or report_date = date '2026-03-31'
), sched as (
  select s.accession, s.table_index, s.schedule_seq from int_page_schedule s semi join acc using (accession)
), drow as (
  select d.accession, d.row_index, d.table_index, d.row_in_table, s.schedule_seq,
    trim(regexp_replace(coalesce(list_filter(d.cells, x -> trim(regexp_replace(x, '[\s\x{00A0}]+', ' ', 'g')) <> '')[1], ''), '[\s\x{00A0}]+', ' ', 'g')) as label
  from stg_filed_document_row d join sched s on s.accession = d.accession and s.table_index = d.table_index
), fvp as (
  select p.accession, p.row_index, p.fact_id, p.context_id, p.displayed_text, try_cast(p.scale as integer) as scale, f.value_numeric
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  semi join acc a on a.accession = p.accession
  where f.concept_local = 'InvestmentOwnedAtFairValue' and f.concept_namespace glob 'http://fasb.org/us-gaap/*'
    and not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), posrow as (
  select accession, context_id, row_index from int_page_position where placement_status = 'one_row'
  union
  select accession, context_id, row_index from int_name_corrected_page_cell where row_index is not null
), pos as (
  select r.accession, r.context_id, r.cik, r.report_date, r.is_published, r.is_cash, pr.row_index, s.schedule_seq,
    case when fc.status in ('normalised', 'corrected') then fc.value end as fv, fc.status as fv_status
  from int_row_corrected r semi join acc a on a.accession = r.accession
  left join posrow pr on pr.accession = r.accession and pr.context_id = r.context_id
  left join stg_filed_document_row d on d.accession = pr.accession and d.row_index = pr.row_index
  left join sched s on s.accession = d.accession and s.table_index = d.table_index
  left join int_field_corrected fc on fc.accession = r.accession and fc.context_id = r.context_id and fc.field = 'fair_value'
), rowfv as (
  select v.accession, v.row_index,
    count(distinct v.fact_id) fv_facts, count(distinct v.value_numeric) fv_values, max(v.value_numeric) printed_fv,
    max(power(10, coalesce(v.scale, 0)) * power(10, -coalesce(length(regexp_extract(v.displayed_text, '\.(\d+)', 1)), 0))) printing_unit,
    string_agg(distinct coalesce(sr.role, 'none') || coalesce('/' || sr.role_rule::varchar, ''), ',') roles,
    bool_or(sr.role = 'aggregate') any_aggregate,
    bool_or(sr.role = 'not_schedule' and sr.role_rule = 1) any_no_identifier,
    string_agg(distinct v.context_id, ',') contexts
  from fvp v left join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
  group by 1, 2
), tot as (
  select d.*, a.cik, a.report_date, rf.fv_facts, rf.fv_values, rf.printed_fv, rf.printing_unit, rf.roles, rf.contexts,
    lower(d.label) as l,
    case when regexp_matches(lower(d.label), '^total') then 'label_total'
         when rf.any_aggregate then 'aggregate_role'
         when rf.any_no_identifier then 'no_identifier'
         else 'other' end as kind
  from drow d join rowfv rf on rf.accession = d.accession and rf.row_index = d.row_index
  join acc a on a.accession = d.accession
  where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
), lev as (
  select *, case
    when kind <> 'label_total' then 'unlabelled'
    when regexp_matches(l, 'lien|debt|equity|secured|structured finance|preferred|notes|loan') then 'class'
    when regexp_matches(l, 'controlled|affiliated') then 'affiliation'
    when regexp_matches(l, '^total (investments|investment portfolio|portfolio investments)') then 'grand'
    else 'other_total' end as level,
    regexp_replace(regexp_replace(regexp_replace(regexp_replace(lower(label), '^total\s*', ''), '\(?\s*continued\s*\)?', '', 'g'),
        '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g') as key
  from tot
), r1 as (
  select t.accession, t.row_index,
    (select max(h.row_index) from int_page_heading h
      where h.accession = t.accession and h.schedule_seq = t.schedule_seq and h.row_index < t.row_index
        and not h.is_continuation and h.norm_text = t.key and t.key <> '') as r1_open
  from lev t where t.level not in ('grand', 'unlabelled')
), r2 as (
  select t.accession, t.row_index,
    (select max(u.row_index) from lev u where u.accession = t.accession and u.schedule_seq = t.schedule_seq
       and u.kind = 'label_total' and u.row_index < t.row_index) as r2_prev
  from lev t
), blk as (
  select t.*, case when t.level = 'grand' then -1 else r1.r1_open end as r1_open, coalesce(r2.r2_prev, -1) as r2_open
  from lev t left join r1 using (accession, row_index) left join r2 using (accession, row_index)
), summed as (
  select b.*,
    (select count(*) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n,
    (select count(*) filter (where not p.is_published) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n_unpub,
    (select count(*) filter (where p.fv is null) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n_nofv,
    (select coalesce(sum(p.fv), 0) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_sum,
    (select count(*) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r2_open and p.row_index < b.row_index) r2_n,
    (select coalesce(sum(p.fv), 0) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r2_open and p.row_index < b.row_index) r2_sum
  from blk b
), res as (
  select *,
    case when r1_open is not null then r1_sum - printed_fv end as r1_diff,
    case when r1_open is not null then (r1_sum - printed_fv) / printing_unit end as r1_diff_units,
    r2_sum - printed_fv as r2_diff, (r2_sum - printed_fv) / printing_unit as r2_diff_units
  from summed
)
-- q_t_1c: what the no_identifier / aggregate_role / other rows are: per fund (latest filing), axis set of the row's
-- fair-value contexts, rows, and three example labels.
, ax as (
  select m.accession, m.context_id, string_agg(regexp_extract(m.axis, '[^:]+$'), '+' order by m.axis) axes
  from stg_filed_context_member m semi join acc using (accession) group by 1, 2
), x as (
  select r.cik, r.report_date, r.kind, r.accession, r.row_index, r.label, r.printed_fv,
    coalesce((select string_agg(distinct coalesce(ax.axes, '(none)'), ' | ') from fvp v left join ax on ax.accession = v.accession and ax.context_id = v.context_id
       where v.accession = r.accession and v.row_index = r.row_index), '?') as axes
  from res r where r.kind <> 'label_total'
)
select cik, report_date, kind, axes, count(*) n, sum(printed_fv) / 1e6 fv_m, list(label order by row_index)[1:4] examples
from x where report_date in (select max(report_date) from acc a where a.cik = x.cik)
group by all order by cik, n desc

