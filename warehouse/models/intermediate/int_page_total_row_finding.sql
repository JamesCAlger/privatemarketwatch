-- Totals slice T3 (2026-11-30, controller ruling R12): one finding per printed total row group whose context is not an
-- aggregate and is not explained by a known layout: status context_unresolved or context_not_aggregate of
-- int_page_total_row. One row per finding_id.
--
-- finding_key: what the row is, not where it is filed: the printed label, lowercased, every run of other than a-z and
--   0-9 one space ('label:'); for an unlabelled row the context's identifier label likewise ('identifier:'); for a
--   context with no identifier its members as axis=member, local names, sorted ('members:'); else 'context'.
-- finding_id: the first 16 hex characters of md5(cik | report_date | status | schedule_seq | finding_key), built the way
--   int_text_class_finding builds its id (ruling 1: fund, period, schedule ordinal and label or member key; never the
--   accession, a row number or a count). tests/int_page_total_row_finding_ids_stable.sql recomputes it; the CI fixture
--   compares the ids of two builds.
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

, keyed as (
    select
        f.*
        , case
            when f.printed_label is not null
                then 'label:' || trim(regexp_replace(lower(f.printed_label), '[^a-z0-9]+', ' ', 'g'))
            when f.identifier_label is not null
                then 'identifier:' || trim(regexp_replace(lower(f.identifier_label), '[^a-z0-9]+', ' ', 'g'))
            when m.members is not null then 'members:' || array_to_string(m.members, ',')
            else 'context'
          end as finding_key
    from flagged f
    left join member m on m.accession = f.accession and m.context_id = f.context_id
)

select
    left(md5(cik || '|' || cast(report_date as varchar) || '|' || status || '|' || cast(schedule_seq as varchar) || '|'
        || finding_key), 16) as finding_id
    , cik
    , report_date
    , status
    , schedule_seq
    , finding_key
    , count(*) as printed_rows
    , list(distinct role || '/' || cast(role_rule as varchar)) as roles
    , array_slice(list(accession || '|' || cast(row_index as varchar) || '|' || context_id order by accession, row_index), 1, 3)
        as example_rows
    , min_by(printed_label, [accession, cast(row_index as varchar)]) as printed_label
    , min_by(printed_fair_value, [accession, cast(row_index as varchar)]) as printed_fair_value
    , case status
        when 'context_unresolved' then 'A printed total row whose fair-value context has role unresolved: the rules read it as a position-like row with no term. Not published; the total is not an aggregate, so no block can close on it.'
        when 'context_not_aggregate' then 'A printed total row in the fund schedule whose fair-value context is not_schedule (an excluded axis on it, or no rule): rule 10 does not reach it.'
      end as note
from keyed
group by cik, report_date, status, schedule_seq, finding_key
