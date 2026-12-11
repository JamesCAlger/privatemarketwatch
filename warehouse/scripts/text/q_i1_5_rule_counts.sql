-- Slice I task I1: industry rules loaded per fund and kind (stg_reading_rule), with not_industry entries per kind for the
-- industry_heading rules (int_industry_heading_not_industry) and the date range of each kind. Read only.
select r.cik, r.action as kind, count(*) as rules, min(r.valid_from) as first_from
    , max(coalesce(cast(r.valid_to as varchar), 'open')) as last_to
    , (select count(*) from int_industry_heading_not_industry n where n.cik = r.cik) as not_industry_entries
    , (select string_agg(kind || ' ' || c, ', ' order by kind) from (
          select n.kind, count(*) as c from int_industry_heading_not_industry n where n.cik = r.cik group by 1)) as entries_by_kind
from stg_reading_rule r
where r.action in ('industry_heading', 'industry_member')
group by r.cik, r.action
order by r.cik, r.action
