-- L11 A1: label contexts (every context of a rule with a cut) where the tail after the last ' - ' is one closing bracket at its end and no other bracket,
-- the head has an unmatched opening bracket, and the tail (without the bracket) holds an instrument word: the contexts the bracket move cuts. By fund, published or not.
with c as (
    select r.accession, r.context_id, r.cik, r.core
        , string_split(r.core, ' - ') as sp
        , json_extract_string(s.parameter, '$.cut.instrument_words') as w
    from int_label_read r join stg_reading_rule s on s.rule_id = r.rule_id and s.action = 'label_split'
    where json_extract_string(s.parameter, '$.cut.separator') is not null and r.core like '% - %'
), t as (
    select *, trim(sp[len(sp)]) as tail, trim(substr(core, 1, length(core) - length(sp[len(sp)]) - 3)) as head from c
)
select t.cik, count(*) as contexts, count(*) filter (where pc.accession is not null) as published
from t left join int_page_name_cell pc on pc.accession = t.accession and pc.context_id = t.context_id
where regexp_matches(tail, '^[^()]*\)$') and length(head) - length(replace(head, '(', '')) > length(head) - length(replace(head, ')', ''))
  and regexp_matches(left(tail, length(tail) - 1), w)
group by 1
