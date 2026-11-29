-- C4: FIRST LOOK ONLY (consistency, not correctness; the comparison is task C11): how many positions' rolled-up asset_category and
-- lien_position equal production's (fact_observation, published rows, matched on accession and context). Equal includes both empty.
with f as (
  select accession_number as accession, src_context_id as context_id, any_value(asset_category_as_read) prod_cat
    , any_value(lien_position_as_read) prod_lien, count(*) n_rows
  from fact_observation where is_published group by 1, 2
)
select p.cik, count(*) positions, count(f.accession) as n_matched, count(*) filter (where f.n_rows > 1) multi_rows
  , count(*) filter (where p.rollup_status in ('complete', 'undecided')) with_rollup
  , count(*) filter (where p.prod_asset_category is not distinct from f.prod_cat and f.accession is not null) cat_equal
  , count(*) filter (where p.prod_asset_category is distinct from f.prod_cat and f.accession is not null) cat_differ
  , count(*) filter (where p.prod_lien_position is not distinct from f.prod_lien and f.accession is not null) lien_equal
  , count(*) filter (where p.prod_lien_position is distinct from f.prod_lien and f.accession is not null) lien_differ
  , count(*) filter (where p.prod_lien_position is null and f.prod_lien is null and f.accession is not null) lien_both_empty
from int_text_class_position p
left join f on f.accession = p.accession and f.context_id = p.context_id
group by 1 order by 1
