-- Text slice L final fix wave (2026-11-28): copied from the final review's query b5c_tail_is_name_kind.sql (read-only; run with scripts/slice5/run_sql_db.py from the warehouse folder).
-- Ruling 23 / L3 D1: label-side cut refusals by cause, published positions only (BCRED, HPS dash rules)
with rule as (
  select rule_id, json_extract_string(parameter,'$.cut.separator') sep, json_extract_string(parameter,'$.cut.instrument_words') words,
    json_extract_string(parameter,'$.cut.tail_is_name') tailname
  from main.stg_reading_rule where action='label_split' and json_extract(parameter,'$.cut') is not null
), x as (
  select r.cik, o.is_published, r.core, ru.*,
    trim(string_split(r.core, ru.sep)[len(string_split(r.core, ru.sep))]) as t,
    trim(substr(r.core, 1, length(r.core) - length(string_split(r.core, ru.sep)[len(string_split(r.core, ru.sep))]) - length(ru.sep))) as h
  from int_label_read r join int_label_outcome o using (accession, context_id) join rule ru on ru.rule_id = r.rule_id
  where contains(r.core, ru.sep)
), c as (
  select *, case when h = '' or t = '' then 'empty_part'
                 when not regexp_matches(t, words) then 'no_instrument_word'
                 when regexp_matches(t, tailname) then 'tail_is_name' else 'cut' end as cause,
    regexp_matches(t, words) and regexp_matches(t, tailname) as word_and_name
  from x
)
select cik, is_published, cause, regexp_matches(t, '(?i)[ ,](inc|llc|ltd|limited|corp|corporation|company|plc|lp|l[.]p)[.]?$') as legal_form_end, count(*) n, count(distinct core) labels, min(t) ex_tail1, max(t) ex_tail2
from c where cause = 'tail_is_name' group by all order by 1,2,3
