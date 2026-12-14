-- Slice 6 S4 design, part C: per fund, how many filings with published positions have, in a schedule table: any
-- column a rate_column rule names; a ruled column holding an all-in rate (column_holds all_in_rate); a header naming a
-- rate, spread, coupon, margin or interest (ruled or not); and a header naming an interest rate or coupon that no
-- rate_column rule names. Read-only.
with f as (
    select distinct cik, accession from main.int_row_corrected where is_published
), rc as (
    select distinct cik, table_signature, header_signature, column_holds from main.int_text_rate_rule where action = 'rate_column'
), col as (
    select pc.accession, rc.cik is not null as ruled, rc.column_holds
         , lower(coalesce(pc.header_text, '') || ' ' || coalesce(pc.sub_header_text, '')) as hdr
    from main.int_page_column pc
    left join main.int_page_schedule s on s.accession = pc.accession and s.table_index = pc.table_index
    left join rc on rc.cik = pc.cik and rc.table_signature = s.table_signature and rc.header_signature = pc.header_signature
), per as (
    select f.cik, f.accession
         , coalesce(bool_or(c.ruled), false) as ruled_rate_col
         , coalesce(bool_or(c.column_holds = 'all_in_rate'), false) as ruled_allin_col
         , coalesce(bool_or(regexp_matches(c.hdr, 'rate|spread|coupon|margin|interest|sofr|libor')), false) as rate_header
         , coalesce(bool_or(not c.ruled and regexp_matches(c.hdr, 'interest rate|coupon|all-in|all in')), false) as allin_header_unruled
         , count(c.accession) > 0 as any_header
    from f left join col c on c.accession = f.accession
    group by all
)
select cik, count(*) as filings
     , count(*) filter (where any_header) as with_headed_table
     , count(*) filter (where ruled_rate_col) as with_ruled_rate_col
     , count(*) filter (where ruled_allin_col) as with_ruled_allin_col
     , count(*) filter (where rate_header) as with_rate_header
     , count(*) filter (where allin_header_unruled) as with_unruled_allin_header
from per
group by all
order by 1
