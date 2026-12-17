-- Listing, not a ledger check: published positions whose company the fund's own commitments table lists (int_commitment_company, current
-- period of each filing) while none of that company's published positions in the filing is marked (no commitment status and no issuer
-- commitment note). The query returns the counts of positions and of company-filings (an accession and a company).
-- The owner ruled on 2026-12-17 to keep this group out of the ledger. Reason: of its 280 company-filings, 213 are explained (165 unfunded
-- lines with no published position, 40 fully drawn, 8 equity commitments) and the other 67 show an unfunded amount with no marker found,
-- so a finding per company-filing would be mostly noise. It was group in_table_not_marked of int_commitment_table_detail until then.
-- Expected: 481 positions, 280 company-filings. Run with scripts/slice5/run_sql_db.py against the warehouse database.
with code as (
    select accession, context_id, bool_or(status_code = 'issuer_commitment') as has_issuer_note
    from int_position_status
    group by 1, 2
)

, position as (
    select o.accession, o.context_id, o.cik, o.report_date, o.commitment_status, o.fair_value, o.issuer, o.instrument_text
        , nullif(trim(regexp_replace(regexp_replace(lower(o.issuer), '\([^)]*\)|\*', ' ', 'g'), '[^a-z0-9]+', ' ', 'g')), '') as company_key
        , coalesce(c.has_issuer_note, false) as has_issuer_note
    from int_observation o
    left join code c on c.accession = o.accession and c.context_id = o.context_id
)

, judged as (
    select p.*
        , l.company_key is not null as in_table
        , bool_or(p.commitment_status is not null or p.has_issuer_note) over (partition by p.accession, p.company_key) as company_marked
    from position p
    left join int_commitment_company l on l.accession = p.accession and l.company_key = p.company_key
)

, listed as (
    select * from judged where in_table and not company_marked
)

select 'positions' as measure, count(*) as n from listed
union all
select 'company_filings', count(distinct accession || '|' || company_key) from listed
