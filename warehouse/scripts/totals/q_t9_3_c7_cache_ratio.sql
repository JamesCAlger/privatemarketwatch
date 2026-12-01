-- T9: the C7 run's measured cache behaviour (usage.csv of the class run)
select count(*) requests, sum("in") in_tokens, sum("out") out_tokens, sum(cache_read) cache_read, sum(cache_write) cache_write,
  count(*) filter (where cache_read > 0) reqs_reading, count(*) filter (where cache_write > 0) reqs_writing,
  min(cache_write) filter (where cache_write > 0) min_w, max(cache_write) max_w, round(avg("out")) avg_out
from read_csv_auto('text_runs/2026-11-30_class_run1/usage.csv')
