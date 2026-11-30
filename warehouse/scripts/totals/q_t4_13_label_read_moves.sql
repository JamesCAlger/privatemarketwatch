-- T4: int_label_read rows that changed (old snapshot at 5b6056eb against new), per fund and the old -> new status and
-- unparsed reason, with an example (accession|context, old h0 / h1 -> new h0 / h1). Read-only. Run from warehouse/.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t4/snap/int_label_read_before.parquet'))
select x.cik, x.status || '/' || coalesce(x.unparsed_reason, '-') as old_status
    , y.status || '/' || coalesce(y.unparsed_reason, '-') as new_status
    , (x.head_h0 is distinct from y.head_h0) as h0_moved, (x.head_h1 is distinct from y.head_h1) as h1_moved
    , count(*) as n
    , min(x.accession || '|' || x.context_id || ' : ' || coalesce(x.head_h0, '-') || ' / ' || coalesce(x.head_h1, '-')
        || ' -> ' || coalesce(y.head_h0, '-') || ' / ' || coalesce(y.head_h1, '-')) as example
from b x join int_label_read y on y.accession = x.accession and y.context_id = x.context_id
where x.head_h0 is distinct from y.head_h0 or x.head_h1 is distinct from y.head_h1 or x.status is distinct from y.status
    or x.unparsed_reason is distinct from y.unparsed_reason
group by all order by 1, 6 desc
