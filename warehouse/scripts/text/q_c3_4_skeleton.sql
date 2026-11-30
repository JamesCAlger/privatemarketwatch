-- C3: the skeleton of the mapping CSV: every distinct published instrument text key (lower case of the published value) and every heading key (page_heading_key form) above a published position that holds a class screen word or names a joint venture or cash, per fund, with one printed spelling (the most frequent, ties by text) and positions. Sorted as the mapping CSV is sorted (cik, source, key).
with p as (select cik, accession, context_id from int_row_corrected where is_published),
i as (select n.cik, lower(n.value) k, n.value v from int_name_corrected n where field = 'instrument_text' and is_published and value is not null),
h as (select p.cik, regexp_replace(regexp_replace(regexp_replace(lower(coalesce(text, '')), '\(?\s*continued\s*\)?', '', 'g'), '\(\s*[a-z0-9]{1,3}\s*\)', '', 'g'), '[\s\x{00A0}]', '', 'g') k,
             trim(regexp_replace(regexp_replace(text, '\s*\(continued\)', '', 'gi'), '\s+', ' ', 'g')) v
      from p join int_position_heading using (accession, context_id)),
hs as (select cik, k from h group by 1, 2
       having bool_or(regexp_matches(lower(v), '\b(debt|loans?|liens?|secured|unsecured|subordinated|equity|preferred|common|warrants?|structured|funds?|joint ventures?|notes?|bonds?|stocks?|cash|clo)\b'))),
u as (select cik, 'instrument_text' src, k, v from i union all select h.cik, 'heading', h.k, h.v from h join hs using (cik, k)),
c as (select cik, src, k, v, count(*) n from u group by all)
select cik, src, k, arg_max(v, n order by v desc) text_printed, sum(n) n from c group by 1, 2, 3 order by cik, src desc, k
