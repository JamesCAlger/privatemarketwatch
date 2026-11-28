-- Text slice L task L4: which instrument words the label-cut instrument texts of BCRED and HPS hold (published positions).
-- One row per candidate word: how many distinct instrument texts and positions hold it, and how many hold it only
-- because of that word (no other candidate word). Read-only.
with t as (
    select p.text as instr, count(*) as n
    from int_label_outcome o
    join int_label_part p on p.accession = o.accession and p.context_id = o.context_id and p.part = 'instrument_text'
    where o.is_published and o.cik in ('0001803498', '0001838126') group by 1
)
, w(word) as (values ('units?'), ('shares?'), ('notes?'), ('class'), ('warrants?'), ('preferred'), ('stock'), ('interests?'),
    ('loans?'), ('equity'), ('common'), ('series'), ('debt'), ('lien'), ('bonds?'), ('membership'), ('term'), ('revolver'),
    ('delayed'), ('senior'), ('subordinated'), ('convertible'), ('tranche'), ('securities'), ('certificates?'), ('participation'))
select w.word, count(*) filter (where regexp_matches(lower(t.instr), '\b' || w.word || '\b')) as texts
    , sum(t.n) filter (where regexp_matches(lower(t.instr), '\b' || w.word || '\b')) as positions
from t cross join w group by 1 order by positions desc nulls last
