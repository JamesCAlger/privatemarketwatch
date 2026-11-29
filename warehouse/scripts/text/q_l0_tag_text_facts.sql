-- Text slice L measurement 6, 2026-11-26: (a) facts on published-position contexts whose value is text, by fund and
-- concept; (b) maturity dates held per fund in int_field_corrected (the tag-read layer). Read-only.
with p as (select pp.cik, pp.accession, pp.context_id from int_page_position pp where pp.is_published)
select 'text_fact' as what, p.cik, f.concept as item, count(distinct p.accession || p.context_id) as positions
    , left(regexp_replace(any_value(f.value_text), '[^\x20-\x7E]', '?', 'g'), 60) as example
from p join stg_filed_fact f using (accession, context_id)
where f.value_numeric is null and f.value_text is not null and not f.is_nil
group by 1, 2, 3
union all
select 'field_held', fc.cik, fc.field, count(*), null
from int_field_corrected fc semi join p using (accession, context_id)
where fc.field in ('maturity_date', 'interest_rate', 'spread', 'pik_rate', 'principal_amount', 'shares')
  and coalesce(fc.value_date::varchar, fc.value::varchar) is not null
group by 1, 2, 3
order by 1, 2, 4 desc
