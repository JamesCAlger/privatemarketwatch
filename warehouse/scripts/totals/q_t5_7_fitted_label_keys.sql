-- T5 exploration (FITTED filings only): label keys of blocks with no membership or that do not tie, per fund, with the
-- filings they appear in; and heading keys (norm_text) of the fitted filings' headings of level 1 and above and of every
-- schedule after the first. Read-only. Run from warehouse/.
with fitted as (
    select accession from read_csv('scripts/totals/holdout_2026-11-30.csv', all_varchar = true) where role = 'fitted'
)
select 'label' as k, cik, label_key as key, count(*) as n, string_agg(distinct accession, ' ') as accs
from int_block b semi join fitted f on f.accession = b.accession
where label_key <> ''
group by all
union all
select 'heading', h.cik, h.norm_text || ' L' || h.level || ' S' || h.schedule_seq, count(*), string_agg(distinct h.accession, ' ')
from int_page_heading h semi join fitted f on f.accession = h.accession
where (h.level >= 1 or h.schedule_seq > 1) and not h.is_continuation
group by all
order by 1 desc, 2, 3
