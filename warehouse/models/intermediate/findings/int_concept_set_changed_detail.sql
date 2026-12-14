-- Slice 6 S6 (2026-12-14; plan S6, check "concept set changed against the prior quarter"; scripts/slice6/q_s0_4d_concept_set.sql):
-- one row per fund, report date and concept where the set of concepts filed on the fund's published positions changed against the
-- fund's prior report date in the warehouse: change added (filed now, not at the prior date) or removed (filed at the prior date, not
-- now). A fund's first report date has no prior date and no row. Group concepts_changed (seed check_group).
--   prior_report_date   the fund's previous report date with a published position
--   concept_positions   published positions carrying the concept on the date where it is filed (the report date for added, the prior
--                       date for removed); concept_fair_value their fair value on that date
--   positions, fair_value  the fund-date's size, written once per fund and date (on its first concept row in name order, null on
--                       the others): every published position of the fund on the report date and their fair value. The finding
--                       (int_concept_set_changed_finding_draft) sums them; a changed concept set concerns the whole schedule.
-- The filed facts are the warehouse's own parse of the filing (stg_filed_fact, a view over parquet that resolves only with the working
-- directory warehouse, as dbt.ps1 runs). Reads no production value, id or file.
with published as (
    select accession, context_id, cik, report_date from {{ ref('int_row_corrected') }} where is_published
)

, fact as (
    select distinct p.cik, p.report_date, p.accession, p.context_id, f.concept_local
    from published p
    join {{ ref('stg_filed_fact') }} f on f.accession = p.accession and f.context_id = p.context_id
)

, fv as (
    select accession, context_id, fair_value from {{ ref('int_observation') }}
)

, concept_date as (
    select f.cik, f.report_date, f.concept_local, count(distinct f.accession || '|' || f.context_id) as concept_positions
        , sum(v.fair_value) as concept_fair_value
    from fact f
    left join fv v on v.accession = f.accession and v.context_id = f.context_id
    group by all
)

, fund_date as (
    select p.cik, p.report_date, count(*) as positions, sum(v.fair_value) as fair_value
        , lag(p.report_date) over (partition by p.cik order by p.report_date) as prior_report_date
    from published p
    left join fv v on v.accession = p.accession and v.context_id = p.context_id
    group by p.cik, p.report_date
)

, changed as (
    select d.cik, d.report_date, d.prior_report_date, a.concept_local, 'added' as change, a.concept_positions, a.concept_fair_value
    from fund_date d
    join concept_date a on a.cik = d.cik and a.report_date = d.report_date
    where d.prior_report_date is not null
      and not exists (select 1 from concept_date b where b.cik = d.cik and b.report_date = d.prior_report_date
                      and b.concept_local = a.concept_local)
    union all
    select d.cik, d.report_date, d.prior_report_date, b.concept_local, 'removed', b.concept_positions, b.concept_fair_value
    from fund_date d
    join concept_date b on b.cik = d.cik and b.report_date = d.prior_report_date
    where d.prior_report_date is not null
      and not exists (select 1 from concept_date a where a.cik = d.cik and a.report_date = d.report_date
                      and a.concept_local = b.concept_local)
)

select
    null::varchar as accession
    , null::varchar as context_id
    , c.cik
    , c.report_date
    , c.prior_report_date
    , 'concepts_changed' as group_id
    , c.concept_local
    , c.change
    , c.concept_positions
    , c.concept_fair_value
    , case when row_number() over (partition by c.cik, c.report_date order by c.change, c.concept_local) = 1 then d.positions end
        as positions
    , case when row_number() over (partition by c.cik, c.report_date order by c.change, c.concept_local) = 1 then d.fair_value end
        as fair_value
    , c.change || ' ' || c.concept_local || ' (' || cast(c.concept_positions as varchar) || ' positions) against '
      || cast(c.prior_report_date as varchar) as example
from changed c
join fund_date d on d.cik = c.cik and d.report_date = c.report_date
