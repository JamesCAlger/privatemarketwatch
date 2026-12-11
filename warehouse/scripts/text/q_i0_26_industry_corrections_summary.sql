-- Slice I task I0 (f): summary of docs/i0_industry_corrections.csv (written from q_i0_23 by i0_export_lists.py): per fund,
-- value, key resolution and status, the corrections, distinct targets, quarters, and how the value compares with the
-- printed industry heading and with production.
select cik, value, key_resolution, screen_outcome || '/' || screen_reason as screen, app_outcome as application,
    count(*) as corrections, count(distinct accession || '|' || context_id) as targets, count(distinct report_date) as quarters,
    count(*) filter (where value_vs_heading = 'equal') as eq_heading,
    count(*) filter (where value_vs_heading = 'differs') as differs_heading,
    count(*) filter (where value_vs_heading = 'no_heading') as no_heading,
    count(*) filter (where value_vs_prod = 'equal') as eq_prod,
    string_agg(distinct heading, ' | ') filter (where value_vs_heading = 'differs') as differing_headings
from read_csv('docs/i0_industry_corrections.csv', types = {'cik': 'VARCHAR', 'context_id': 'VARCHAR'})
group by all order by 1, corrections desc, 2
