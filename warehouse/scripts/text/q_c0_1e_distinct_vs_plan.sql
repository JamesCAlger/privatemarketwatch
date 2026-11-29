-- C0 section 1: distinct case-folded instrument texts per fund on three bases, to reconcile with the plan's counts: (a) page source before corrections (int_text_name_read, published, source page), (b) published after corrections (int_name_corrected), (c) b minus a (texts that exist only after corrections or only through the label/other source).
with a as (select cik, lower(trim(regexp_replace(value, '\s+', ' ', 'g'))) k from int_text_name_read where is_published and source = 'page' and part = 'instrument_text'),
b as (select cik, lower(trim(regexp_replace(value, '\s+', ' ', 'g'))) k from int_name_corrected where is_published and field = 'instrument_text'),
a2 as (select cik, count(distinct k) n from a group by cik), b2 as (select cik, count(distinct k) n from b group by cik),
only_b as (select cik, count(distinct k) n from b where k not in (select k from a where a.cik = b.cik) group by cik),
raw_a as (select cik, count(distinct lower(value)) n from int_text_name_read where is_published and source = 'page' and part = 'instrument_text' group by cik)
select a2.cik, raw_a.n distinct_lower_page_uncorrected, a2.n distinct_folded_page_uncorrected, b2.n distinct_folded_published_corrected, coalesce(only_b.n, 0) texts_only_after_corrections
from a2 join b2 using (cik) join raw_a using (cik) left join only_b using (cik) order by 1
