-- Slice 6: do the printed total rows (blocks) carry a cost or a principal figure besides the fair value?
-- Per fund: blocks, blocks whose context has a cost fact, a principal fact, and the blocks that tie on fair value today.
select b.cik, count(*) as blocks
     , count(*) filter (where c.status = 'ties') as ties_fair_value
     , count(*) filter (where f.cost is not null) as with_cost_fact
     , count(*) filter (where f.has_principal) as with_principal_fact
     , count(*) filter (where f.has_shares) as with_shares_fact
from main.int_block b
join main.int_block_check c using (accession, context_id)
left join main.int_context_feature f using (accession, context_id)
group by all order by 1
