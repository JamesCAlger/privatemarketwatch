-- q_t0 copy of scratch/2026-11-30_totals_measure/q_t_4d_double_hidden.sql (self-contained, logic unchanged; BOM removed).
-- Measurement: 4, double recognition and leaks
-- Rule set: none (role counts, no block sums)
-- Read-only: select only, no write.
-- q_t_4d: as q_t_4c, but the twin's fact may be hidden: its row is row_index, else shown_row_index.
-- q_t_4c: double recognition. Contexts that are aggregate today by rules 4 to 6 (int_source_row role aggregate), per
-- fund, all selected filings, split by:
--   placed_on: where the context's visible fair-value fact is printed: a row whose first cell starts 'total'
--              (label_total), another row of a schedule table, a row outside the schedule tables, or not placed.
--   twin_member_total: the same filing has a context with NO identifier member, at least one member on a class axis
--              (InvestmentTypeAxis, FinancialInstrumentAxis), industry axis (EquitySecuritiesByIndustryAxis) or
--              affiliation axis (InvestmentIssuerAffiliationAxis) and no other axis, at the same instant, whose
--              fair-value fact carries the same number (a second route to the same total).
--   same_row_member: that twin's fair-value fact is printed on the same row as the aggregate's (one printed row, two
--              contexts).
with agg as (
  select sr.accession, sr.context_id, sr.cik, sr.report_date, sr.role_rule, cf.fair_value, cf.identifier_label
  from int_source_row sr join int_context_feature cf using (accession, context_id)
  where sr.role = 'aggregate'
), fvp as (
  select p.accession, p.context_id, p.row_index, f.value_numeric
  from stg_filed_fact_placement p join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  where f.concept_local = 'InvestmentOwnedAtFairValue' and f.concept_namespace glob 'http://fasb.org/us-gaap/*' and not p.in_hidden
), fvp_all as (
  select p.accession, p.context_id, coalesce(p.row_index, p.shown_row_index) row_index
  from stg_filed_fact_placement p join stg_filed_fact f on f.accession = p.accession and f.fact_id = p.fact_id
  where f.concept_local = 'InvestmentOwnedAtFairValue' and f.concept_namespace glob 'http://fasb.org/us-gaap/*'
), place as (
  select a.accession, a.context_id, min(v.row_index) row_index from agg a join fvp v using (accession, context_id) group by 1, 2
), rowkind as (
  select pl.accession, pl.context_id, pl.row_index,
    case when pl.row_index is null then 'not_placed'
         when s.table_index is null then 'outside_schedule'
         when regexp_matches(lower(trim(coalesce(list_filter(d.cells, x -> trim(x) <> '')[1], ''))), '^total') then 'label_total_row'
         else 'other_schedule_row' end as placed_on
  from place pl left join stg_filed_document_row d on d.accession = pl.accession and d.row_index = pl.row_index
  left join int_page_schedule s on s.accession = d.accession and s.table_index = d.table_index
), mem as (
  select m.accession, m.context_id
  from stg_filed_context_member m semi join (select distinct accession from agg) x on x.accession = m.accession
  group by 1, 2
  having bool_and(regexp_extract(m.axis, '[^:]+$') in ('InvestmentTypeAxis', 'FinancialInstrumentAxis', 'EquitySecuritiesByIndustryAxis', 'InvestmentIssuerAffiliationAxis'))
), memfv as (
  select cf.accession, cf.context_id, cf.fair_value, cf.instant_date from mem join int_context_feature cf using (accession, context_id)
  where cf.fair_value is not null and not cf.has_identifier_member
), j as (
  select a.*, coalesce(rk.placed_on, 'not_placed') placed_on,
    (select count(*) from memfv m join int_context_feature acf on acf.accession = a.accession and acf.context_id = a.context_id
       where m.accession = a.accession and m.fair_value = a.fair_value and m.instant_date = acf.instant_date) twin_count,
    (select count(*) from memfv m join fvp_all v on v.accession = m.accession and v.context_id = m.context_id
       where m.accession = a.accession and m.fair_value = a.fair_value and v.row_index = rk.row_index) same_row_member,
    (select string_agg(m.context_id, ',') from memfv m where m.accession = a.accession and m.fair_value = a.fair_value) twins
  from agg a left join rowkind rk using (accession, context_id)
)
select cik, role_rule, placed_on, count(*) aggregates, count(*) filter (where twin_count > 0) with_twin_member_total,
  count(*) filter (where same_row_member > 0) twin_on_same_row, round(sum(fair_value) / 1e6, 1) fv_m,
  list(identifier_label || ' = ' || fair_value::bigint || coalesce(' [twin ' || twins || ']', '') order by report_date desc)
    filter (where twin_count > 0)[1:2] as twin_examples
from j group by all order by cik, role_rule, placed_on

