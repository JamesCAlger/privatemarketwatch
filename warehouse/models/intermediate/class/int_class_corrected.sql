-- Text slice C task C10 (2026-11-29): the class of every published position AFTER the class corrections, in production's schema. One row per
-- (accession, context_id, field) for the six fields asset_category, lien_position, instrument_type, asset_class, exposure_type,
-- index_classification. Later tasks read this model for the published production-schema class.
-- Lineage: it reads int_class_position (the read after the issuer-kind correction, with the roll-up looked up again) and
-- int_class_position_read (the read before any class correction) and int_correction_class (the corrections). int_class_position does not read
-- it and int_class_position_read has no path to a class correction; the read side models (int_text_class_*) have no path to it.
--   value             the value after corrections: the correction's value where a correction applies to the field of the position (outcome
--                     applied, or a correction the read reproduces or a withdrawal of an absent value: the correction states the value,
--                     so it stands over an issuer-kind effect), else the roll-up of int_class_position (which holds the effect of an
--                     applied issuer category). '(empty)' is the roll-up's empty lien or type; null is no value.
--   value_read        the roll-up of the read as int_class_position_read gives it (before any class correction)
--   correction_id     the correction of this position and field that states the value (applied, reproduced_by_read or already_absent), else
--                     null; correction_outcome applied | reproduced | absent says which
--   reason            of an applied correction: its reason class (empty when none: rollup_undecided, read_has_no_value, class_basis_label_only,
--                     class_basis_unsure_rule); issuer_kind_correction where no correction names the field but an applied issuer category
--                     changed the roll-up; null otherwise
--   differs_from_read value is distinct from value_read. True on every applied correction (it is applied because it differs from the read).
--   rule_id           slice 6 S2 follow-up (2026-12-14): the class_rollup rule that gave value (int_class_position
--                     prod_<field>_rule_id, the roll-up looked up with the corrected issuer kind where that correction applies); null
--                     where a correction states the value (correction_id names it) and where the roll-up gives no value. New column.
-- A correction on a context that is not a published position has no row here (the model starts from the published positions); int_correction_class
-- rejects it. Nothing here says a value is right: agreement of the read with a correction is consistency, not correctness.
with pos as (
    select * from {{ ref('int_class_position') }}
)

, rd as (
    select * from {{ ref('int_class_position_read') }}
)

, long as (
    {%- set fields = ['asset_category', 'lien_position', 'instrument_type', 'asset_class', 'exposure_type', 'index_classification'] %}
    {%- for f in fields %}
    select p.accession, p.context_id, p.cik, p.report_date, '{{ f }}' as field, p.prod_{{ f }} as value, r.prod_{{ f }} as value_read
        , p.issuer_kind_correction_id, p.prod_{{ f }}_rule_id as rollup_rule_id
    from pos p
    join rd r on r.accession = p.accession and r.context_id = p.context_id
    {% if not loop.last %}union all{% endif %}
    {%- endfor %}
)

, corr as (
    select
        accession
        , context_id
        , field_row as field
        , min(correction_id) as correction_id
        , arg_min(value_after, correction_id) as value_after
        , arg_min(outcome_key, correction_id) as outcome_key
    from {{ ref('int_correction_class') }}
    where field_row <> 'issuer_kind'
      and (outcome_key in ('no_op|reproduced_by_read', 'no_op|already_absent') or outcome_key like 'applied|%')
    group by 1, 2, 3
)

select
    l.accession
    , l.context_id
    , l.cik
    , l.report_date
    , l.field
    , case when c.correction_id is not null then c.value_after else l.value end as value
    , l.value_read
    , c.correction_id
    , case split_part(c.outcome_key, '|', 1)
        when 'applied' then 'applied'
        when 'no_op' then case split_part(c.outcome_key, '|', 2) when 'reproduced_by_read' then 'reproduced' else 'absent' end
      end as correction_outcome
    , case
        when split_part(c.outcome_key, '|', 1) = 'applied' then nullif(split_part(c.outcome_key, '|', 2), '')
        when c.correction_id is null and l.issuer_kind_correction_id is not null
             and l.value is distinct from l.value_read then 'issuer_kind_correction'
      end as reason
    , (case when c.correction_id is not null then c.value_after else l.value end) is distinct from l.value_read as differs_from_read
    , case when c.correction_id is null and l.value is not null then l.rollup_rule_id end as rule_id
from long l
left join corr c on c.accession = l.accession and c.context_id = l.context_id and c.field = l.field
