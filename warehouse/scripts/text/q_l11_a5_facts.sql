-- L11 A5: for the 19 contexts: the rows their facts are printed in (stg_filed_fact_placement), the printed issuer cell of each row, and the printed text of the row above and below
with k as (
    select r.accession, r.context_id, r.value as page_issuer, r.other_value as label_issuer
    from int_text_name_read r join int_page_name_cell c on c.accession = r.accession and c.context_id = r.context_id
    where r.part = 'issuer' and r.status = 'differ' and r.difference_kind = 'different' and c.cik = '0001803498' and c.report_date = date '2022-09-30'
), f as (
    select k.context_id, k.page_issuer, k.label_issuer, fp.row_index, count(*) as facts, count(distinct fp.concept) as concepts
    from k join stg_filed_fact_placement fp on fp.accession = k.accession and fp.context_id = k.context_id
    group by 1, 2, 3, 4
)
select f.context_id, f.page_issuer, f.label_issuer, count(*) as rows_with_facts, min(f.row_index) as min_row, max(f.row_index) as max_row, sum(f.facts) as facts
from f group by 1, 2, 3 order by min_row
