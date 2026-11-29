-- C4: the headings, sources and read of one example position (a lien_without_debt case)
select 'heading' k, cast(heading_level as varchar) a, cast(heading_rank as varchar) b, cast(distance_rows as varchar) c, text d, null e
from int_position_heading where accession = '0001803498-22-000021' and context_id = 'i036c95575c9441c5a3abe6b7bb805181_I20220930'
union all
select 'source', source, field, value, rule_id, cast(heading_rank as varchar) from int_text_class_source
where accession = '0001803498-22-000021' and context_id = 'i036c95575c9441c5a3abe6b7bb805181_I20220930'
union all
select 'read', field, value, status, source, cast(conflicts as varchar) from int_text_class_read
where accession = '0001803498-22-000021' and context_id = 'i036c95575c9441c5a3abe6b7bb805181_I20220930'
