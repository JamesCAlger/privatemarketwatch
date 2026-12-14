-- Slice 6 S6 (2026-12-14): every pair of the check "printed number against tagged number" (int_page_tag_differs_detail): basis, fund,
-- date, published field, read field, tag, page number, cell text, column header, published value and status. Then, for the record,
-- the 47 pairs of S4p by whether S6a or a correction settled them (published value equals the page number). Read-only.
select 'pair' as part, group_id, cik, cast(report_date as varchar) as report_date, field, read_field, round(tag_value, 4) as tag
     , round(page_value, 4) as page, cell_text, header_text, round(published_value, 4) as published, published_status
     , null::bigint as n
from int_page_tag_differs_detail
union all
select 'settled', basis, cik, null, field, null, null, null, null, null, null, status, count(*)
from (
    select 'accepted_read' as basis, r.cik, x.field, r.accession, r.context_id
    from int_text_rate_read r
    cross join lateral (values ('spread_cash', r.spread_cash_status), ('pik_spread', r.pik_spread_status),
                               ('all_in_rate', r.all_in_rate_status), ('pik_rate', r.pik_rate_status)) x(field, st)
    semi join (select accession, context_id from int_row_corrected where is_published) p using (accession, context_id)
    where x.st in ('differs_from_tag', 'printed_wins_over_tag')
    union all
    select 'proposed_read', t.cik, t.field, t.accession, t.context_id
    from int_text_check_number_tag t
    semi join (select accession, context_id from int_row_corrected where is_published) p using (accession, context_id)
    where t.verdict = 'differs'
) a
cross join lateral (select case when exists (select 1 from int_page_tag_differs_detail d where d.accession = a.accession
                                             and d.context_id = a.context_id and d.read_field = a.field)
                                then 'open' else 'settled or listed under the accepted read' end as status) s
group by all
order by 1, 2, 3, 4
