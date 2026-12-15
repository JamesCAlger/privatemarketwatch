-- Slice 6 S5 industry rulings (2026-12-15): the donor table (int_industry_fill_donor). Per fund and fill source: filled positions,
-- donor rows, positions with one donor and with several, the most donors of one position. Then the new finding
-- (int_industry_fill_other_filing_finding) with its size. Read-only.
with per_pos as (
    select cik, industry_fill_source, accession, context_id, count(*) as donors
    from main.int_industry_fill_donor
    group by all
)
select 'donors' as part, cik, industry_fill_source, count(*) as filled_positions, sum(donors) as donor_rows
     , count(*) filter (where donors = 1) as one_donor, count(*) filter (where donors > 1) as several_donors, max(donors) as max_donors
     , null::varchar as finding_id, null::double as fair_value_latest, null::double as fair_value_all, null::varchar as example
from per_pos
group by all
union all
select 'finding', cik, group_id, positions, null, null, null, null, finding_id, fair_value_latest, fair_value_all, example
from main.int_industry_fill_other_filing_finding
order by 1, 2, 3
