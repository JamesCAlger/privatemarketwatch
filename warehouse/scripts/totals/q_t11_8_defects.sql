-- T11: the two production defects of AGENTS.md checked on the comparison side. (a) per fund at 2026-03-31: production's
-- published sum against the filed total (fact_fund_period), the fund-total blocks of cmp_block and their production
-- status; (b) published positions this layer has and production does not (cmp_row_set new_only), non-cash, per fund and
-- date. Read-only.
select 'a' as part, f.cik, f.report_date::varchar as d, f.investments_at_fair_value_filed as filed
    , f.published_fair_value as prod_published, f.difference_to_filed_on_basis as prod_diff_on_basis
    , (select string_agg(b.comparison || ' row ' || b.row_index, ', ') from cmp_block b
       where b.cik = f.cik and b.report_date = f.report_date and b.schedule_seq = 1
         and b.filed_value = f.investments_at_fair_value_filed) as fund_total_blocks
from fact_fund_period f where f.report_date = '2026-03-31'
union all
select 'b', r.cik, r.report_date::varchar, count(*), sum(r.new_fair_value), null, string_agg(distinct r.cause || '|' || coalesce(r.cause_detail, ''), ', ')
from cmp_row_set r left join int_source_row s on s.accession = r.accession and s.context_id = r.context_id
where r.side = 'new_only' and r.basis = 'published' and not coalesce(s.is_cash, false)
group by r.cik, r.report_date
order by 1, 2, 3
