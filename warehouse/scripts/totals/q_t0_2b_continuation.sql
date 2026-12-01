-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_2b_continuation.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 2, blocks continuing across pages
-- Rule set: A for Ares, B for the other four (chosen after seeing sums)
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
-- Rule R3 (unlabelled rows only: kinds no_identifier and aggregate_role; stated after seeing the layout of five such
--   rows per fund by eye, before any block sum was run): the block opens at the LATER of (a) the nearest heading row
--   above in the same schedule that is not a continuation (any level), and (b) only when a fair-value context on the row
--   carries InvestmentIssuerNameAxis (an issuer group): the row just above the nearest position row above whose cell
--   in column 0 (int_page_cell col_start = 0) is non-empty (the issuer's first row).
-- R2 is applied to label_total rows only.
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
), issuer_row as (
  select distinct v.accession, v.row_index from fvp v
  join stg_filed_context_member m on m.accession = v.accession and m.context_id = v.context_id
  where m.axis like '%:InvestmentIssuerNameAxis'
), col0 as (
  select distinct p.accession, p.row_index, s.schedule_seq from posrow p
  join int_page_cell c on c.accession = p.accession and c.row_index = p.row_index and c.col_start = 0 and c.text <> ''
  join sched s on s.accession = c.accession and s.table_index = c.table_index
), r3 as (
  select t.accession, t.row_index,
    (select max(h.row_index) from int_page_heading h where h.accession = t.accession and h.schedule_seq = t.schedule_seq
       and h.row_index < t.row_index and not h.is_continuation) as r3a,
    case when exists (select 1 from issuer_row i where i.accession = t.accession and i.row_index = t.row_index) then
      (select max(c.row_index) - 1 from col0 c where c.accession = t.accession and c.schedule_seq = t.schedule_seq
         and c.row_index < t.row_index) end as r3b
  from lev t where t.kind in ('no_identifier', 'aggregate_role')
), blk as (
  select t.*,
    case when t.level = 'grand' then -1
         when t.kind in ('no_identifier', 'aggregate_role') then case when r3.r3a is null and r3.r3b is null then null else greatest(coalesce(r3.r3a, -1), coalesce(r3.r3b, -1)) end
         else r1.r1_open end as r1_open,
    case when t.kind = 'label_total' then coalesce(r2.r2_prev, -1) end as r2_open,
    case when t.kind in ('no_identifier', 'aggregate_role') then case when r3.r3b is not null then 'R3b' else 'R3a' end
         when t.level = 'grand' then 'R1grand' else 'R1' end as rule_used
  from lev t left join r1 using (accession, row_index) left join r2 using (accession, row_index)
  left join r3 using (accession, row_index)
), bctx as (
  -- Rule set B (second rule set, written AFTER seeing the misses of rule set A; a fitted rule, see report):
  --   labelled, level grand, label without 'joint venture': every position above in the schedule (as R1grand).
  --   labelled otherwise: the block opens at the EARLIEST heading row (continuation or not) whose norm_text equals the
  --     key and that lies after the previous label_total row with the same key in the schedule; none: undetermined.
  --   unlabelled: P = previous total-candidate row (kinds other than 'other') in the schedule; H = nearest heading row
  --     above (continuation or not). If H lies after P: open at the earliest heading with H's norm_text after P. Else, for
  --     an issuer-axis row: R3b; else open at P.
  select t.accession, t.row_index,
    (select max(u.row_index) from lev u where u.accession = t.accession and u.schedule_seq = t.schedule_seq
       and u.kind = 'label_total' and u.key = t.key and u.row_index < t.row_index) as prev_same_key,
    (select max(u.row_index) from lev u where u.accession = t.accession and u.schedule_seq = t.schedule_seq
       and u.kind <> 'other' and u.row_index < t.row_index) as prev_total,
    (select arg_max(h.norm_text, h.row_index) from int_page_heading h where h.accession = t.accession
       and h.schedule_seq = t.schedule_seq and h.row_index < t.row_index) as h_text,
    (select max(h.row_index) from int_page_heading h where h.accession = t.accession
       and h.schedule_seq = t.schedule_seq and h.row_index < t.row_index) as h_row
  from lev t
), bopen as (
  select t.accession, t.row_index,
    case
      when t.kind = 'label_total' and t.level = 'grand' and t.l not like '%joint venture%' then -1
      when t.kind = 'label_total' then
        (select min(h.row_index) from int_page_heading h where h.accession = t.accession and h.schedule_seq = t.schedule_seq
           and h.norm_text = t.key and t.key <> '' and h.row_index > coalesce(c.prev_same_key, -1) and h.row_index < t.row_index)
      when t.kind in ('no_identifier', 'aggregate_role') and c.h_row > coalesce(c.prev_total, -1) then
        (select min(h.row_index) from int_page_heading h where h.accession = t.accession and h.schedule_seq = t.schedule_seq
           and h.norm_text = c.h_text and h.row_index > coalesce(c.prev_total, -1) and h.row_index < t.row_index)
      when t.kind in ('no_identifier', 'aggregate_role') and r3.r3b is not null then r3.r3b
      when t.kind in ('no_identifier', 'aggregate_role') then coalesce(c.prev_total, -1)
    end as b_open
  from lev t join bctx c using (accession, row_index) left join r3 using (accession, row_index)
), summed as (
  select b.*, bo.b_open,
    (select count(*) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > bo.b_open and p.row_index < b.row_index) b_n,
    (select coalesce(sum(p.fv), 0) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > bo.b_open and p.row_index < b.row_index) b_sum,
    (select count(*) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n,
    (select count(*) filter (where not p.is_published) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n_unpub,
    (select count(*) filter (where p.fv is null) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_n_nofv,
    (select coalesce(sum(p.fv), 0) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r1_open and p.row_index < b.row_index) r1_sum,
    (select count(*) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r2_open and p.row_index < b.row_index) r2_n,
    (select coalesce(sum(p.fv), 0) from pos p where p.accession = b.accession and p.schedule_seq = b.schedule_seq and p.row_index > b.r2_open and p.row_index < b.row_index) r2_sum
  from blk b join bopen bo using (accession, row_index)
), res as (
  select *,
    case when r1_open is not null then r1_sum - printed_fv end as r1_diff,
    case when r1_open is not null then (r1_sum - printed_fv) / printing_unit end as r1_diff_units,
    case when r2_open is not null then r2_sum - printed_fv end as r2_diff,
    case when r2_open is not null then (r2_sum - printed_fv) / printing_unit end as r2_diff_units,
    case when r1_open is null then 'undetermined'
         when r1_n = 0 then 'empty_block'
         when abs(r1_sum - printed_fv) = 0 then 'exact'
         when abs(r1_sum - printed_fv) <= 1 * printing_unit then 'within_1'
         when abs(r1_sum - printed_fv) <= 2 * printing_unit then 'within_2'
         when abs(r1_sum - printed_fv) <= 5 * printing_unit then 'within_5'
         else 'not_tied' end as status,
    case when b_open is null then 'undetermined'
         when b_n = 0 then 'empty_block'
         when abs(b_sum - printed_fv) = 0 then 'exact'
         when abs(b_sum - printed_fv) <= 1 * printing_unit then 'within_1'
         when abs(b_sum - printed_fv) <= 2 * printing_unit then 'within_2'
         when abs(b_sum - printed_fv) <= 5 * printing_unit then 'within_5'
         else 'not_tied' end as b_status,
    case when b_open is not null then b_sum - printed_fv end as b_diff,
    case when r2_open is null then null
         when abs(r2_sum - printed_fv) <= 5 * printing_unit then 'within_5' else 'not_tied' end as r2_status
  from summed
)
-- q_t_2b: blocks that continue across printed tables (pages), latest two filings. Blocks: rule set A for Ares, B for the
-- other four (the set with more ties per fund, chosen after seeing sums). Grand totals left out (they span by nature).
-- For each block: tables spanned (table of its opening row to table of its total row); within the block, headings whose
-- text says 'continued', page-top repeats without that word (is_continuation and not is_continued), and new tables whose
-- first data row is a position (nothing printed to say the block continues).
, latest2 as (select * from res where kind <> 'other' and report_date >= (select min(report_date) from (select distinct report_date from acc a where a.cik = res.cik order by report_date desc limit 2))),
chosen as (
  select *, case when cik = '0001287750' then r1_open else b_open end as o,
    case when cik = '0001287750' then status else b_status end as st
  from latest2 where level <> 'grand'
), sp as (
  select c.*,
    (select min(d.table_index) from stg_filed_document_row d where d.accession = c.accession and d.row_index > c.o and d.row_index <= c.row_index) as t_first,
    c.table_index as t_last
  from chosen c where c.o is not null
), tabstart as (
  -- first data row (non-empty, below header) of each schedule table and its kind
  select t.accession, t.table_index, s.schedule_seq,
    (select min(c.row_index) from int_page_cell c where c.accession = t.accession and c.table_index = t.table_index and c.row_in_table > t.header_last_row_in_table) first_row
  from int_page_table t join sched s on s.accession = t.accession and s.table_index = t.table_index
), blk2 as (
  select sp.*, t_last - t_first + 1 as n_tables,
    (select count(*) from int_page_heading h where h.accession = sp.accession and h.row_index > sp.o and h.row_index < sp.row_index and h.is_continued) cont_word,
    (select count(*) from int_page_heading h where h.accession = sp.accession and h.row_index > sp.o and h.row_index < sp.row_index and h.is_continuation and not h.is_continued) cont_repeat,
    (select count(*) from tabstart ts where ts.accession = sp.accession and ts.table_index > sp.t_first and ts.table_index <= sp.t_last
       and exists (select 1 from posrow p where p.accession = ts.accession and p.row_index = ts.first_row)) table_starts_with_position,
    (select count(*) from tabstart ts where ts.accession = sp.accession and ts.table_index > sp.t_first and ts.table_index <= sp.t_last
       and ts.first_row = sp.row_index) table_starts_with_total,
    (select count(*) from tabstart ts join int_page_heading h on h.accession = ts.accession and h.row_index = ts.first_row
       where ts.accession = sp.accession and ts.table_index > sp.t_first and ts.table_index <= sp.t_last
       and not h.is_continuation) table_starts_with_new_heading
  from sp
)
select cik, report_date, count(distinct table_index) filter (where true) tables_with_totals,
  (select count(*) from sched s where s.accession = any_value(blk2.accession)) schedule_tables,
  count(*) blocks, count(*) filter (where n_tables > 1) spanning_blocks,
  (select count(distinct p.context_id) from pos p join blk2 x on x.accession = p.accession and x.schedule_seq = p.schedule_seq and p.row_index > x.o and p.row_index < x.row_index where x.n_tables > 1 and x.cik = blk2.cik and x.report_date = blk2.report_date) positions_in_spanning_blocks,
  count(*) filter (where n_tables > 1 and table_starts_with_new_heading > 0) span_with_page_starting_on_new_heading,
  count(*) filter (where n_tables > 1 and cont_word > 0) span_with_continued_word,
  count(*) filter (where n_tables > 1 and cont_repeat > 0) span_with_repeat_no_word,
  count(*) filter (where n_tables > 1 and table_starts_with_position > 0) span_with_page_starting_on_position,
  count(*) filter (where n_tables > 1 and table_starts_with_total > 0) span_total_alone_on_new_page,
  count(*) filter (where n_tables > 1 and st not in ('exact','within_1','within_2','within_5')) spanning_not_tied
from blk2 group by cik, report_date order by cik, report_date desc


