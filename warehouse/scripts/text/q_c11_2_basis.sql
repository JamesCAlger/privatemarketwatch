-- C11: the comparison basis. Positions of int_class_position, matched to production's published rows (fact_observation is_published) on
-- accession and context id directly, and through cmp_row_set.production_context_id; rows per key on production's side; cmp_row_set side.
with f as (
    select cik, accession_number, src_context_id, count(*) n_rows, count(distinct asset_category_as_read) n_cat
        , count(distinct coalesce(lien_position_as_read, '~')) n_lien, count(distinct coalesce(instrument_type_as_read, '~')) n_type
        , count(distinct coalesce(asset_class, '~')) n_ac, count(distinct coalesce(exposure_type, '~')) n_ex
        , count(distinct coalesce(index_classification, '~')) n_ix
    from fact_observation where is_published group by 1, 2, 3
)
, rs as (
    select accession, context_id, any_value(side) side, any_value(production_context_id) pctx, count(*) n
    from cmp_row_set where basis = 'published' group by 1, 2
)
select p.cik
    , count(*) positions
    , count(f.accession_number) matched_direct
    , count(*) filter (where f.accession_number is null and rs.pctx is not null) with_pctx_unmatched
    , count(f2.accession_number) filter (where f.accession_number is null) matched_via_pctx
    , count(*) filter (where f.n_rows > 1) multi_rows
    , count(*) filter (where f.n_cat > 1 or f.n_lien > 1 or f.n_type > 1 or f.n_ac > 1 or f.n_ex > 1 or f.n_ix > 1) multi_values
    , count(*) filter (where rs.side = 'both') side_both
    , count(*) filter (where rs.side is null) no_row_set
    , count(*) filter (where x.cik is not null) in_excluded_quarter
    , count(*) filter (where f.accession_number is null and x.cik is not null) unmatched_excluded
    , count(*) filter (where f.accession_number is null and x.cik is null) unmatched_other
    , count(*) filter (where f.accession_number is not null and rs.side <> 'both') matched_not_both
from int_class_position p
left join f on f.accession_number = p.accession and f.src_context_id = p.context_id
left join rs on rs.accession = p.accession and rs.context_id = p.context_id
left join f f2 on f2.accession_number = p.accession and f2.src_context_id = rs.pctx
left join cmp_excluded_quarter x on x.cik = p.cik and x.report_date = p.report_date
group by 1 order by 1
