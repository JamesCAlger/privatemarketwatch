-- Text slice L final fix wave (2026-11-28, ruling 34): unparsed labels on the published basis after corrections, per fund and reason key (the
-- suffix _no_page_row for a position with no printed row): the numbers of var label_unparsed_max. Read-only.
select o.cik, coalesce(o.unparsed_reason, '') || case when pc.accession is null then '_no_page_row' else '' end as reason_key
    , count(*) as positions, count(distinct r.core) as labels
from int_label_outcome o
join int_row_corrected rc on rc.accession = o.accession and rc.context_id = o.context_id and rc.is_published
left join int_page_name_cell pc on pc.accession = o.accession and pc.context_id = o.context_id
left join int_label_read r on r.accession = o.accession and r.context_id = o.context_id
where o.outcome = 'unparsed'
group by all order by 1, 2
