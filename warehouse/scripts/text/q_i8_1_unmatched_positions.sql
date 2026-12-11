-- Task I8: per fund, all quarters: warehouse published positions (int_row_coverage) against production's published rows
-- (fact_observation is_published), matched on accession and context id, with the absolute fair value on each side (each side's
-- own fair value). Warehouse positions with no production row are not in fact_observation.
with w as (
    select cik, accession, context_id, abs(fair_value) as fv_abs from main.int_row_coverage
)

, f as (
    select cik, accession_number, src_context_id, abs(fair_value) as fv_abs from main.fact_observation where is_published
)

, wside as (
    select w.cik, count(*) as wh_positions, sum(w.fv_abs) as wh_fv_abs
        , count(*) filter (where f.src_context_id is null) as wh_positions_no_production_row
        , sum(w.fv_abs) filter (where f.src_context_id is null) as wh_fv_abs_no_production_row
    from w left join f on f.accession_number = w.accession and f.src_context_id = w.context_id
    group by 1
)

, fside as (
    select f.cik, count(*) as prod_rows, sum(f.fv_abs) as prod_fv_abs
        , count(*) filter (where w.context_id is null) as prod_rows_no_wh_position
        , sum(f.fv_abs) filter (where w.context_id is null) as prod_fv_abs_no_wh_position
        , count(*) filter (where w.context_id is not null) as matched_rows
        , sum(f.fv_abs) filter (where w.context_id is not null) as prod_fv_abs_matched
    from f left join w on w.accession = f.accession_number and w.context_id = f.src_context_id
    group by 1
)

select w.cik, w.wh_positions, f.matched_rows, w.wh_positions_no_production_row
    , round(w.wh_fv_abs / 1e6, 1) as wh_fv_abs_musd, round(w.wh_fv_abs_no_production_row / 1e6, 1) as wh_fv_abs_no_prod_musd
    , f.prod_rows, f.prod_rows_no_wh_position
    , round(f.prod_fv_abs / 1e6, 1) as prod_fv_abs_musd, round(f.prod_fv_abs_matched / 1e6, 1) as prod_fv_abs_matched_musd
    , round(f.prod_fv_abs_no_wh_position / 1e6, 1) as prod_fv_abs_no_wh_musd
from wside w
full join fside f using (cik)
order by 1
