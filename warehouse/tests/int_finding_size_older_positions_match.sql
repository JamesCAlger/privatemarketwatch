-- Slice 6 S8 (2026-12-15): the row lists int_finding_size_older restates for the older finding sources give each finding exactly the
-- position count the finding model counts itself (its positions column, or rows for row coverage), so the restated grouping is the
-- finding's own. The text rate finding counts unpublished held rows too; so does this model. One row per finding that differs. Error.
with own as (
    select 'int_text_rate_finding' as "check", finding_id, positions from {{ ref('int_text_rate_finding') }}
    union all select 'int_text_class_finding', finding_id, positions from {{ ref('int_text_class_finding') }}
    union all select 'int_text_class_constraint_finding', finding_id, positions from {{ ref('int_text_class_constraint_finding') }}
    union all select 'int_text_name_finding', finding_id, positions from {{ ref('int_text_name_finding') }}
    union all select 'int_name_corrected_finding', finding_id, positions from {{ ref('int_name_corrected_finding') }}
    union all select 'int_industry_finding', finding_id, positions from {{ ref('int_industry_finding') }}
    union all select 'int_maturity_page_finding', finding_id, positions from {{ ref('int_maturity_page_finding') }}
    union all select 'int_row_coverage_finding', finding_id, rows from {{ ref('int_row_coverage_finding') }}
)
select o."check", o.finding_id, o.positions as own_positions, s.positions as size_positions
from own o
left join {{ ref('int_finding_size_older') }} s on s."check" = o."check" and s.finding_id = o.finding_id
where s.positions is distinct from o.positions
