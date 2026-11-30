-- C11 fix round 1: not_yet_explained groups that look like this layer's vocabulary lines (docs/c11_vocabulary_leads.csv, through
-- l8_export_list.py), for the owner's read of the vocabulary sheet. Groups: a printed cell text whose vocabulary line gives a value production
-- does not hold, on asset_category or instrument_type (one row per fund, text and pair). Not listed: the heading-only equity rows (a heading
-- states equity: not a vocabulary question), the rows with no type read (production takes a type word from the issuer name or identifier,
-- q_c11f_6), the lien rows (one issuer, q_c11f_1). Nothing in the vocabulary is changed.
select case cik when '0001287750' then 'Ares' when '0001803498' then 'BCRED' when '0001812554' then 'Blue Owl' when '0001837532' then 'Apollo'
            when '0001838126' then 'HPS' end as fund
    , cik, deciding_text as printed_text, deciding_field, field, value_here, value_production
    , count(distinct accession || '|' || context_id) as positions, min(accession || ' ' || context_id) as example
from cmp_class
where cause = 'not_yet_explained' and field in ('asset_category', 'instrument_type') and value_here is not null and value_production is not null
  and category_source = 'cell'
group by all
order by fund, printed_text
