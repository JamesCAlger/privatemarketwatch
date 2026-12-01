-- T9: characters per uncached input token in the C7 class run (bundle characters of the sent units / usage input tokens)
with u as (select unit_key, sum("in") as tokens_in, count(*) as requests from read_csv_auto('text_runs/2026-11-30_class_run1/usage.csv') group by 1),
m as (select unit_key, cast(bundle_chars as integer) as chars from read_csv('text_runs/2026-11-30_class_run1/manifest.tsv', delim = '\t', header = true, all_varchar = true, quote = ''))
select sum(m.chars * u.requests) as chars_sent, sum(u.tokens_in) as tokens_in, round(sum(m.chars * u.requests) / sum(u.tokens_in), 3) as chars_per_token
from u join m using (unit_key)
