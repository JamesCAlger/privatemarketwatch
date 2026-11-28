-- L10: the final counts of text slice L on the five funds (all quarters, published positions), for the HANDOFF and baseline section 10.
-- Run against warehouse/target/warehouse.duckdb after the full build. Fund keys are ciks; agreement is consistency, not correctness.
-- 1. rows per model
select 'int_label' as model, count(*) as n from int_label union all select 'int_label_read', count(*) from int_label_read
union all select 'int_label_part', count(*) from int_label_part union all select 'int_label_outcome', count(*) from int_label_outcome
union all select 'int_page_name_rule', count(*) from int_page_name_rule union all select 'int_page_name_cell (published positions)', count(*) from int_page_name_cell
union all select 'int_text_name_read', count(*) from int_text_name_read union all select 'int_text_name_held', count(*) from int_text_name_held
union all select 'int_text_name_withheld', count(*) from int_text_name_withheld union all select 'int_text_name_finding', count(*) from int_text_name_finding
union all select 'int_text_name_agreement', count(*) from int_text_name_agreement union all select 'int_text_name_constraint', count(*) from int_text_name_constraint
union all select 'int_text_name_worklist (units)', count(*) from int_text_name_worklist union all select 'int_correction_name', count(*) from int_correction_name
union all select 'int_name_corrected', count(*) from int_name_corrected union all select 'cmp_name', count(*) from cmp_name order by 1;
-- 2. page against label per fund and part, all quarters
select cik, part, sum(positions) as positions, sum(compared) as compared, sum(agree) as agree, sum(compared) - sum(agree) as differ
    , round(100.0 * sum(agree) / nullif(sum(compared), 0), 2) as pct_agree, sum(page_only) as page_only, sum(label_only) as label_only
from int_text_name_agreement group by 1, 2 order by 2, 1;
-- 3. the same at the latest quarter of each fund
select a.cik, a.part, a.report_date, a.positions, a.compared, a.agree, round(a.share_agree, 2) as pct_agree
from int_text_name_agreement a
where a.report_date = (select max(report_date) from int_text_name_agreement b where b.cik = a.cik and b.part = a.part)
order by 2, 1;
-- 4. held rows and findings by fund and constraint
select h.cik, h.constraint_name, count(*) as held_rows from int_text_name_held h group by 1, 2 order by 2, 1;
select f.cik, f.constraint_name, count(*) as findings, sum(f.positions) as positions from int_text_name_finding f group by 1, 2 order by 2, 1;
select 'held total' as k, count(*) as n from int_text_name_held union all select 'findings total', count(*) from int_text_name_finding;
-- 5. withheld label instruments by fund
select cik, count(*) as withheld, count(*) filter (where cell_tail is not null) as with_cell_tail, count(*) filter (where is_published) as published from int_text_name_withheld group by 1 order by 1;
-- 6. labels no rule reads, published, by fund and reason
select cik, unparsed_reason, count(*) as labels from int_label_outcome where outcome = 'unparsed' and is_published group by 1, 2 order by 1, 2;
select outcome, count(*) as labels from int_label_outcome where is_published group by 1 order by 1;
-- 7. constraint results over every row
select constraint_name, result, count(*) as n from int_text_name_constraint group by 1, 2 order by 1, 2;
-- 8. name corrections by outcome and reason
select outcome_key, field, count(*) as n from int_correction_name group by 1, 2 order by 1, 2;
-- 9. comparison with production: result and cause by field
select field, coalesce(cause, result) as key, count(*) as n from cmp_name group by 1, 2 order by 1, 3 desc;
-- 10. the page source of published values
select part, source, grade, count(*) as n from int_text_name_read where is_published and level is null and part in ('issuer', 'instrument_text') group by 1, 2, 3 order by 1, 2, 3;
-- 11. residue run verdicts
select verdict, count(*) as units, sum(unit_positions) as positions from int_text_name_proposal_verdict group by 1 order by 1;
