-- Totals slice T3 (2026-11-30, controller ruling R12): one finding per printed total row group whose context is not an
-- aggregate and is not explained by a known layout: status context_unresolved or context_not_aggregate of
-- int_page_total_row. One row per finding_id.
--
-- finding_key: what the row is, not where it is filed: the printed label, lowercased, every run of other than a-z and
--   0-9 one space ('label:'); for an unlabelled row the context's identifier label likewise ('identifier:'); for a
--   context with no identifier its members as axis=member, local names, sorted ('members:'); else 'context'. Fix round 1:
--   a text empty after normalising (punctuation only) falls through to the next branch, so no key ends with ':'
--   (tests/int_page_total_row_finding_key_not_empty.sql).
-- schedule_identity (final fix wave, 2026-12-01): which schedule the row is in, by what the schedule holds, the same
--   steps as the block findings' schedule identity (macro block_check, ruling 19), so the id survives a re-filing that
--   adds or reorders a schedule: 'entity:<members>' when every printed position of the schedule carries one entity
--   member set (seed aggregate_axis, entity_axis); else 'fund' when the schedule prints a published position; else
--   'entity:<members>' when its positions carry one entity member set; else 'entity:<members>' when the row's own
--   context carries an entity member; else 'schedule:<seq>' (the ordinal, a fallback that does not survive a
--   reordering). Before 2026-12-01 the id held schedule_seq itself (the table ordinal).
-- id_schedule_key: 'schedule:<seq>' only when two schedules of one filing give the same schedule_identity, status and
--   finding_key (the identity alone would merge two findings); else null.
-- finding_id: the first 16 hex characters of md5(cik | report_date | status | schedule_identity | finding_key
--   [ | id_schedule_key ]), built the way int_text_class_finding builds its id (ruling 1: fund, period, schedule and
--   label or member key; never the accession, a row number or a count). tests/int_page_total_row_finding_ids_stable.sql
--   recomputes it; the CI fixture compares the ids of two builds. schedule_seq is kept as a column (the smallest
--   ordinal of the group), for display only.
with flagged as (
    select t.*, cf.identifier_label
    from {{ ref('int_page_total_row') }} t
    left join {{ ref('int_context_feature') }} cf on cf.accession = t.accession and cf.context_id = t.context_id
    where t.status in ('context_unresolved', 'context_not_aggregate')
)

, member as (
    select
        m.accession
        , m.context_id
        , list_sort(list(regexp_replace(m.axis, '^.*:', '') || '=' || regexp_replace(m.member, '^.*:', ''))) as members
    from {{ ref('stg_filed_context_member') }} m
    semi join flagged f on f.accession = m.accession and f.context_id = m.context_id
    group by 1, 2
)

-- schedule identity: the steps of macro block_check (ruling 19), on the flagged rows' filings
, entity_axis as (
    select axis from {{ ref('aggregate_axis') }} where entity_axis
)

, context_entity as (
    select m.accession, m.context_id
        , array_to_string(list_sort(list(distinct regexp_replace(m.member, '^.*:', ''))), '+') as entity
    from {{ ref('stg_filed_context_member') }} m
    join entity_axis e on regexp_replace(m.axis, '^.*:', '') = e.axis
    semi join flagged f on f.accession = m.accession
    group by 1, 2
)

, schedule_content as (
    select
        p.accession
        , s.schedule_seq
        , count(*) as positions
        , count(ce.entity) as positions_with_entity
        , count(distinct ce.entity) as entities
        , min(ce.entity) as entity
        , bool_or(p.is_published) as has_published
    from {{ ref('int_page_position') }} p
    join {{ ref('int_page_schedule') }} s on s.accession = p.accession and s.table_index = p.table_index
    left join context_entity ce on ce.accession = p.accession and ce.context_id = p.context_id
    semi join flagged f on f.accession = p.accession
    where p.placement_status = 'one_row'
    group by 1, 2
)

, keyed as (
    select
        f.*
        , coalesce(
            'label:' || nullif(trim(regexp_replace(lower(coalesce(f.printed_label, '')), '[^a-z0-9]+', ' ', 'g')), '')
            , 'identifier:' || nullif(trim(regexp_replace(lower(coalesce(f.identifier_label, '')), '[^a-z0-9]+', ' ', 'g')), '')
            , 'members:' || nullif(array_to_string(coalesce(m.members, []), ','), '')
            , 'context'
          ) as finding_key
        , case
            when sc.positions_with_entity = sc.positions and sc.entities = 1 then 'entity:' || sc.entity
            when coalesce(sc.has_published, false) then 'fund'
            when sc.entities = 1 then 'entity:' || sc.entity
            when re.entity is not null then 'entity:' || re.entity
            else 'schedule:' || cast(f.schedule_seq as varchar)
          end as schedule_identity
    from flagged f
    left join member m on m.accession = f.accession and m.context_id = f.context_id
    left join schedule_content sc on sc.accession = f.accession and sc.schedule_seq = f.schedule_seq
    left join context_entity re on re.accession = f.accession and re.context_id = f.context_id
)

, disambiguated as (
    select
        *
        , case when count(distinct schedule_seq) over (partition by accession, status, schedule_identity, finding_key) > 1
            then 'schedule:' || cast(schedule_seq as varchar) end as id_schedule_key
    from keyed
)

select
    left(md5(cik || '|' || cast(report_date as varchar) || '|' || status || '|' || schedule_identity || '|'
        || finding_key || coalesce('|' || id_schedule_key, '')), 16) as finding_id
    , cik
    , report_date
    , status
    , schedule_identity
    , id_schedule_key
    , min(schedule_seq) as schedule_seq
    , finding_key
    , count(*) as printed_rows
    , list(distinct coalesce(role, '(none)') || '/' || coalesce(cast(role_rule as varchar), '-')) as roles
    , array_slice(list(accession || '|' || cast(row_index as varchar) || '|' || context_id order by accession, row_index), 1, 3)
        as example_rows
    , min_by(printed_label, [accession, cast(row_index as varchar)]) as printed_label
    , min_by(printed_fair_value, [accession, cast(row_index as varchar)]) as printed_fair_value
    , case status
        when 'context_unresolved' then 'A printed total row whose fair-value context has role unresolved: the rules read it as a position-like row with no term. Not published; the total is not an aggregate, so no block can close on it.'
        when 'context_not_aggregate' then 'A printed total row in the fund schedule whose fair-value context is not_schedule (an excluded axis on it, or no rule): rule 10 does not reach it.'
      end as note
from disambiguated
group by cik, report_date, status, schedule_identity, id_schedule_key, finding_key
