-- T11: the members production has no row for in the production-only misses: context, this layer's value, cmp_row_set
-- cause and detail, cash flag. Read-only.
with b as (select accession, row_index, report_date, unnest(no_production_row_contexts) as ctx from cmp_block
           where comparison in ('production_only_miss', 'both_miss') and members_no_production_row > 0)
select b.report_date, b.row_index, b.ctx, r.cause, r.cause_detail, r.new_fair_value, s.is_cash, r.basis
from b left join cmp_row_set r on r.accession = b.accession and r.context_id = b.ctx and r.side = 'new_only'
left join int_source_row s on s.accession = b.accession and s.context_id = b.ctx
order by 1, 2, 3
