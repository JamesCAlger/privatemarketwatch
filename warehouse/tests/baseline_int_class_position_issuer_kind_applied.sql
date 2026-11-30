-- Text slice C task C10: the positions whose issuer kind an applied issuer-category correction set (int_class_position issuer_kind_from
-- correction), against var class_issuer_kind_applied_max (0 on 2026-11-29: all 31 issuer_category corrections say CORPORATE and agree with
-- the read's company). A first one moves the position's exposure type, asset class and index classification: look at it, then raise the
-- ceiling with the measured effect (baseline section C10). Returns one row when the count is over the ceiling. A baseline test (not run in
-- the CI fixture).
select count(*) as positions, {{ var('class_issuer_kind_applied_max') }} as max_rows
from {{ ref('int_class_position') }}
where issuer_kind_from = 'correction'
having count(*) > {{ var('class_issuer_kind_applied_max') }}
