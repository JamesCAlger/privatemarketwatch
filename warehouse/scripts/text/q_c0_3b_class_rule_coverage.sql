-- C0 section 3: published positions each existing vocabulary rule would touch today. The class-like rule is label_is_equity (instrument_type): positions of the same fund whose printed instrument text (published, after corrections) equals the rule's parameter after case-folding, and positions whose text only contains it. label_is_industry rules are listed for completeness (industry, not class): positions whose level-0 or level-1 heading text equals the parameter. No model reads either action today (seeds/reading_action.csv lists them; the grep of models is in the baseline).
with r as (select cik, rule_id, action, lower(trim(parameter)) prm, parameter from stg_reading_rule where action in ('label_is_equity', 'label_is_industry')),
pub as (select cik, accession, context_id from int_row_corrected where is_published),
it as (select accession, context_id, lower(trim(regexp_replace(value, '\s+', ' ', 'g'))) k from int_name_corrected where field = 'instrument_text' and is_published),
hd as (select accession, context_id, lower(trim(regexp_replace(regexp_replace(text, '\s*\(continued\)?', '', 'gi'), '\s+', ' ', 'g'))) k from int_position_heading),
e as (
  select r.cik, r.rule_id, r.action, r.parameter,
         (select count(*) from pub join it using (accession, context_id) where pub.cik = r.cik and it.k = r.prm) as instrument_equal,
         (select count(*) from pub join it using (accession, context_id) where pub.cik = r.cik and contains(it.k, r.prm)) as instrument_contains,
         (select count(distinct (pub.accession, pub.context_id)) from pub join hd using (accession, context_id) where pub.cik = r.cik and hd.k = r.prm) as heading_equal
  from r
)
select cik, action, count(*) rules, sum(instrument_equal) instrument_equal, sum(instrument_contains) instrument_contains, sum(heading_equal) heading_equal,
       string_agg(parameter || ' (' || instrument_equal || ')', '; ' order by instrument_equal desc) filter (where action = 'label_is_equity') equity_rule_detail,
       count(*) filter (where heading_equal > 0) industry_rules_hit
from e group by cik, action order by cik, action
