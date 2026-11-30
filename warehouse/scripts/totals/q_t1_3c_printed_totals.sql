-- Task T1, measurement 3c: every printed total-row candidate of the FITTED filings (each fund's latest two, baseline
-- section 1; holdout filings are not read) and whether its fair-value context(s) would move to aggregate under the
-- seed (q_t1_3_moved.sql test, seed read from disk; run from warehouse/). Total-row candidate as in q_t0_4e: a row of a
-- schedule table with a visible us-gaap investment fair-value fact that is no position's printed row. Per fund, filing,
-- kind (label_total, aggregate_role, no_identifier, other) and outcome: moves (every fair-value context on the row
-- moves), partly (some), stays_aggregate (already aggregate by rules 4 to 6), no (none moves); with the reasons a
-- context does not move. Read-only.
with acc as (
  select accession, cik, report_date from (
    select cik, report_date, accession, dense_rank() over (partition by cik order by report_date desc) rk
    from (select distinct cik, report_date, accession from int_row_corrected)
  ) where rk <= 2
), seed as (
    select axis, kind from read_csv('seeds/aggregate_axis.csv', header = true, all_varchar = true)
), sched as (
  select s.accession, s.table_index, s.schedule_seq from int_page_schedule s semi join acc using (accession)
), drow as (
  select d.accession, d.row_index, d.table_index, s.schedule_seq,
    trim(regexp_replace(coalesce(list_filter(d.cells, x -> trim(regexp_replace(x, '[\s\x{00A0}]+', ' ', 'g')) <> '')[1], ''), '[\s\x{00A0}]+', ' ', 'g')) as label
  from stg_filed_document_row d join sched s on s.accession = d.accession and s.table_index = d.table_index
), fvp as (
  select distinct p.accession, p.row_index, p.context_id
  from stg_filed_fact_placement p
  join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  join concept_map cm on cm.field = 'fair_value' and cm.concept_local = f.concept_local and f.concept_namespace glob cm.namespace_pattern
  semi join acc a on a.accession = p.accession
  where not p.in_hidden and p.row_index is not null and not coalesce(f.is_nil, false)
), posrow as (
  select accession, context_id, row_index from int_page_position where placement_status = 'one_row'
  union
  select accession, context_id, row_index from int_name_corrected_page_cell where row_index is not null
), ctxmem as (
  select m.accession, m.context_id,
    bool_and(sd.kind is not null) as all_listed,
    string_agg(distinct regexp_replace(m.axis, '^.*:', ''), ',') filter (where sd.kind is null) as unlisted_axes
  from (select distinct accession, context_id from fvp) c
  join stg_filed_context_member m on m.accession = c.accession and m.context_id = c.context_id
  left join seed sd on sd.axis = regexp_replace(m.axis, '^.*:', '') and sd.kind in ('class', 'industry', 'affiliation', 'issuer')
  group by 1, 2
), ctxinfo as (
  -- per context on a total-row candidate: its role now, and whether the seed test moves it (and why not)
  select v.accession, v.row_index, v.context_id, sr.role, sr.role_rule,
    cf.is_filing_period_end, cf.fair_value_source, cf.fair_value, cf.has_term_fact,
    cm.all_listed, cm.unlisted_axes
  from fvp v
  left join int_source_row sr on sr.accession = v.accession and sr.context_id = v.context_id
  left join int_context_feature cf on cf.accession = v.accession and cf.context_id = v.context_id
  left join ctxmem cm on cm.accession = v.accession and cm.context_id = v.context_id
), ctxmove as (
  select *,
    role = 'not_schedule' and role_rule = 1 and is_filing_period_end and fair_value_source = 'standard'
      and coalesce(all_listed, exists (select 1 from seed where kind = 'none')) as moves,
    case
      when role = 'aggregate' then 'already aggregate'
      when not (role = 'not_schedule' and role_rule = 1) then 'role ' || role || '/' || role_rule
      when not is_filing_period_end then 'not period end'
      when not coalesce(all_listed, true) then 'axis not listed: ' || unlisted_axes
    end as why_not
  from ctxinfo
), rowagg as (
  select accession, row_index, count(*) n_ctx, count(*) filter (where moves) n_moves,
    bool_or(role = 'aggregate') any_aggregate, bool_or(role = 'not_schedule' and role_rule = 1) any_no_identifier,
    count(*) filter (where moves and (has_term_fact or fair_value is null)) n_moves_flagged,
    string_agg(distinct why_not, '; ') filter (where not moves) as why_not
  from ctxmove group by 1, 2
), tot as (
  select d.*, a.cik, a.report_date, r.*,
    case when regexp_matches(lower(d.label), '^total') then 'label_total'
         when r.any_aggregate then 'aggregate_role'
         when r.any_no_identifier then 'no_identifier'
         else 'other' end as kind
  from drow d join rowagg r using (accession, row_index)
  join acc a on a.accession = d.accession
  where not exists (select 1 from posrow p where p.accession = d.accession and p.row_index = d.row_index)
)
select cik, report_date, kind,
  case when n_moves = n_ctx then 'moves' when n_moves > 0 then 'partly'
       when any_aggregate then 'stays_aggregate' else 'no' end as outcome,
  count(*) as rows_, sum(n_moves_flagged) as moved_ctx_cross_check_or_fv_conflict,
  string_agg(distinct why_not, ' || ') as why_not, min(row_index) as sample_row
from tot group by all order by 1, 2 desc, 3, 4
