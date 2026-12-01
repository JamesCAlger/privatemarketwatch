-- T11: production rows printed inside a block's span that are no member, per fund and comparison; production rows of the
-- filings with no single placed fair-value fact (the span cannot hold them). Read-only.
with f as (select distinct cik, accession, prod_rows_unplaced_in_filing from cmp_block)
select b.cik, b.level
    , count(*) as blocks
    , count(*) filter (where prod_rows_in_span_not_member > 0) as blocks_with_span_rows
    , sum(prod_rows_in_span_not_member) as span_rows
    , sum(prod_only_rows_in_span_not_member) as span_prod_only_rows
    , round(sum(prod_value_in_span_not_member) / 1e6, 3) as span_value_musd
    , (select sum(prod_rows_unplaced_in_filing) from f where f.cik = b.cik) as unplaced_rows_all_filings
from cmp_block b group by all order by all
