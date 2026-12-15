-- Slice 6 S0 item 4d: concept set of each fund's published position facts per report date against the prior date.
with fc as (
    select distinct r.cik, r.report_date, f.concept_local
    from main.int_row_corrected r
    join main.stg_filed_fact f on f.accession = r.accession and f.context_id = r.context_id
    where r.is_published
), d as (select distinct cik, report_date from fc)
, seq as (select cik, report_date, lag(report_date) over (partition by cik order by report_date) as prior_date from d)
, added as (
    select s.cik, s.report_date, a.concept_local from seq s join fc a on a.cik = s.cik and a.report_date = s.report_date
    where s.prior_date is not null
      and not exists (select 1 from fc b where b.cik = s.cik and b.report_date = s.prior_date and b.concept_local = a.concept_local)
), removed as (
    select s.cik, s.report_date, b.concept_local from seq s join fc b on b.cik = s.cik and b.report_date = s.prior_date
    where not exists (select 1 from fc a where a.cik = s.cik and a.report_date = s.report_date and a.concept_local = b.concept_local)
)
select cik, report_date, 'added' as change, string_agg(concept_local, ', ' order by concept_local) as concepts from added group by all
union all
select cik, report_date, 'removed', string_agg(concept_local, ', ' order by concept_local) from removed group by all
order by 1, 2, 3
