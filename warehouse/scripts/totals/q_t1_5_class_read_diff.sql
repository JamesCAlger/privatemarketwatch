-- Task T1: int_text_class_read differed in 21 rows between the before and after snapshots (scratch, not in the
-- repository). Per differing key (accession, context, field): which columns differ. The three list columns
-- (conflicts, superseded, held) are compared as written and sorted, to tell a list-order difference from a content one.
-- Reads the snapshot Parquet under scratch/2026-11-30_totals_t1/snap (run from warehouse/). Read-only.
with b as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_text_class_read_before.parquet'))
, a as (select * from read_parquet('../scratch/2026-11-30_totals_t1/snap/int_text_class_read_after.parquet'))
, ob as (select * from b except all select * from a)
, k as (select distinct accession, context_id, field from ob)
select k.accession, k.context_id, k.field
    , (select count(*) from b x where x.accession = k.accession and x.context_id = k.context_id and x.field = k.field) as n_before
    , (select count(*) from a x where x.accession = k.accession and x.context_id = k.context_id and x.field = k.field) as n_after
    , bb.value is distinct from aa.value as value_differs
    , bb.status is distinct from aa.status as status_differs
    , bb.heading_distance is distinct from aa.heading_distance as distance_differs
    , bb.conflicts is distinct from aa.conflicts as conflicts_differs
    , list_sort(bb.conflicts) is distinct from list_sort(aa.conflicts) as conflicts_sorted_differs
    , bb.superseded is distinct from aa.superseded as superseded_differs
    , list_sort(bb.superseded) is distinct from list_sort(aa.superseded) as superseded_sorted_differs
    , bb.held is distinct from aa.held as held_differs
    , list_sort(bb.held) is distinct from list_sort(aa.held) as held_sorted_differs
    , bb.held_summary is distinct from aa.held_summary as held_summary_differs
    , bb.held_summary as held_summary_before, aa.held_summary as held_summary_after
from k
left join b bb using (accession, context_id, field)
left join a aa using (accession, context_id, field)
order by 1, 2
