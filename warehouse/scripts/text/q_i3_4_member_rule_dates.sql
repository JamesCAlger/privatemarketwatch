-- Slice I task I3 part C: each industry_member rule against the quarters its (member, industry) pair was seen: an industry block
-- of the fund (int_industry_block, any block status) whose tagged member is the rule's member and whose industry_keys (the
-- page keys of its published positions' industry_text) hold the rule's industry_key, within the rule's dates. new_valid_to: the last
-- quarter seen, or open ('') where that quarter is the fund's latest filing (latest report_date of int_row_corrected).
-- changed: the rule's valid_to differs from new_valid_to.
with seen as (
    select r.rule_id, b.report_date
    from int_industry_member_rule r
    join int_industry_block b
        on b.cik = r.cik and b.member = r.member
        and (r.valid_from is null or b.report_date >= r.valid_from) and (r.valid_to is null or b.report_date <= r.valid_to)
    where list_contains(list_transform(coalesce(b.industry_texts, []), t -> lower(regexp_replace(t, '\s+', '', 'g'))), r.industry_key)
)
, latest as (select cik, max(report_date) as latest from int_row_corrected group by 1)
, agg as (
    select r.rule_id, r.cik, r.member, r.industry_key, r.valid_from, r.valid_to
        , min(s.report_date) as first_seen, max(s.report_date) as last_seen, count(distinct s.report_date) as quarters_seen
        , l.latest
    from int_industry_member_rule r
    left join seen s on s.rule_id = r.rule_id
    join latest l on l.cik = r.cik
    group by all
)
select *
    , case when last_seen = latest then '' else coalesce(cast(last_seen as varchar), '(never)') end as new_valid_to
    , coalesce(cast(valid_to as varchar), '') <> case when last_seen = latest then '' else coalesce(cast(last_seen as varchar), '(never)') end as changed
from agg
order by cik, member, valid_from
