-- Fix round 1: q_t4_12_column_moves.sql run against the version 3 snapshot (scratch/2026-11-30_totals_t4/snap/*_v3.parquet, taken
-- from the build of f062ec27) instead of 5b6056eb: what version 4 moved against version 3.
-- T4: which columns moved, old (snapshot at 5b6056eb) against new, joined on the table's key, per fund, for the published
-- name and class models and the name read: int_name_corrected (accession, context_id, field), int_class_position
-- (accession, context_id), int_text_name_read (accession, context_id, part, level; rows on one side only counted as
-- 'row_only_before' / 'row_only_after'). Read-only. Run from warehouse/.
with nb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_name_corrected_v3.parquet'))
, cb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_class_position_v3.parquet'))
, rb as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_text_name_read_v3.parquet'))
, n as (
    select x.cik, 'int_name_corrected:' || x.field as t, unnest([
        case when x.value is distinct from y.value then 'value' end
        , case when x.value_read is distinct from y.value_read then 'value_read' end
        , case when x.source_read is distinct from y.source_read then 'source_read' end
        , case when x.rule_id_read is distinct from y.rule_id_read then 'rule_id_read' end
        , case when x.grade_read is distinct from y.grade_read then 'grade_read' end
        , case when x.status is distinct from y.status then 'status' end
        , case when x.value_grade is distinct from y.value_grade then 'value_grade' end
        , case when x.page_value is distinct from y.page_value then 'page_value' end
        , case when x.label_value is distinct from y.label_value then 'label_value' end
        , case when x.label_rule_id is distinct from y.label_rule_id then 'label_rule_id' end
        , case when x.differs_from_page is distinct from y.differs_from_page then 'differs_from_page' end
        , case when x.label_unparsed_reason is distinct from y.label_unparsed_reason then 'label_unparsed_reason' end
      ]) as col
    from nb x join int_name_corrected y on y.accession = x.accession and y.context_id = x.context_id and y.field = x.field
)
, c as (
    select x.cik, 'int_class_position' as t, unnest([
        case when x.category is distinct from y.category then 'category' end
        , case when x.category_status is distinct from y.category_status then 'category_status' end
        , case when x.category_source is distinct from y.category_source then 'category_source' end
        , case when x.category_grade is distinct from y.category_grade then 'category_grade' end
        , case when x.category_rule_id is distinct from y.category_rule_id then 'category_rule_id' end
        , case when x.lien is distinct from y.lien then 'lien' end
        , case when x.lien_status is distinct from y.lien_status then 'lien_status' end
        , case when x.instrument_type is distinct from y.instrument_type then 'instrument_type' end
        , case when x.instrument_type_status is distinct from y.instrument_type_status then 'instrument_type_status' end
        , case when x.issuer_kind is distinct from y.issuer_kind then 'issuer_kind' end
        , case when x.prod_asset_category is distinct from y.prod_asset_category then 'prod_asset_category' end
        , case when x.prod_lien_position is distinct from y.prod_lien_position then 'prod_lien_position' end
        , case when x.prod_instrument_type is distinct from y.prod_instrument_type then 'prod_instrument_type' end
        , case when x.rollup_status is distinct from y.rollup_status then 'rollup_status' end
      ]) as col
    from cb x join int_class_position y on y.accession = x.accession and y.context_id = x.context_id
)
, r as (
    select coalesce(x.cik, y.cik) as cik, 'int_text_name_read:' || coalesce(x.part, y.part) as t, unnest([
        case when x.accession is null then 'row_only_after' end
        , case when y.accession is null then 'row_only_before' end
        , case when x.accession is not null and y.accession is not null and x.value is distinct from y.value then 'value' end
        , case when x.accession is not null and y.accession is not null and x.source is distinct from y.source then 'source' end
        , case when x.accession is not null and y.accession is not null and x.status is distinct from y.status then 'status' end
        , case when x.accession is not null and y.accession is not null and x.grade is distinct from y.grade then 'grade' end
        , case when x.accession is not null and y.accession is not null and x.other_value is distinct from y.other_value then 'other_value' end
      ]) as col
    from rb x full join int_text_name_read y
        on y.accession = x.accession and y.context_id = x.context_id and y.part = x.part and y.level is not distinct from x.level
)
select cik, t, col, count(*) as n
from (select * from n union all select * from c union all select * from r)
where col is not null
group by all order by 2, 1, 3
