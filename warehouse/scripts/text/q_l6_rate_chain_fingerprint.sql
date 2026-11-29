-- Text slice L task L6: a fingerprint of the rate chain's outputs (slice R), taken before and after the task's build to show the rate chain is unchanged:
-- row count and md5 of the ordered rows (as JSON) of the bundles, the worklist, the verdicts, the read and the proposed positions. Read-only.
select 'int_text_bundle' as model, count(*) as n, md5(string_agg(to_json(t)::varchar, '|' order by to_json(t)::varchar)) as fp from int_text_bundle t
union all select 'int_text_worklist', count(*), md5(string_agg(to_json(t)::varchar, '|' order by to_json(t)::varchar)) from int_text_worklist t
union all select 'int_text_proposal_verdict', count(*), md5(string_agg(to_json(t)::varchar, '|' order by to_json(t)::varchar)) from int_text_proposal_verdict t
union all select 'int_text_rate_read', count(*), md5(string_agg(to_json(t)::varchar, '|' order by to_json(t)::varchar)) from int_text_rate_read t
union all select 'int_text_rate_proposed', count(*), md5(string_agg(to_json(t)::varchar, '|' order by to_json(t)::varchar)) from int_text_rate_proposed t;
