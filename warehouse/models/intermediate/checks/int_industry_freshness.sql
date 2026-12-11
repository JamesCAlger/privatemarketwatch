-- Text slice I task I4 (2026-12-07): freshness. Where the same printed issuer sits under a different industry in a fund's
-- consecutive quarters. A listing only: it reads int_industry_read and writes nothing back (no value, grade or fill changes), and
-- it does not say which quarter is right.
--
-- Pattern: int_text_class_freshness (slice C task C5): keyed on text, not on a position (the warehouse matches no position across
-- quarters), so the SET of industries under the issuer in the previous quarter is compared with the set in this quarter. Named
-- int_industry_ (not int_text_) because it reads int_industry_read, which sits on the corrected side (controller ruling 2026-12-07).
--
-- Keys. Issuer: the issuer the read gives (int_industry_read.issuer), case-folded and trimmed; a position with no issuer is not
-- compared. Industry: macro page_heading_key of industry_text (lower case, '(continued)', bracketed marks and white space removed),
-- so a change only in case, spacing or '(continued)' is not a change. '&' against 'and' IS a change (a rename when the fund makes
-- it for every issuer). Only industry_text (printed) is compared, never industry_filled.
-- Quarters. The previous quarter is the fund's previous report date in the read; a gap of more than 3 months is not compared. An
-- issuer absent in the previous quarter is not compared (its two nearest printed quarters are then not consecutive filings).
-- An issuer printed in both quarters but with no industry_text on one side or both is not compared (q_i4_2 counts them).
--
-- change_kind:
--   fund_rename      ONE row per (fund, quarter, before industry, after industry): the before industry became the after industry
--                    for nearly every issuer that carried it. Of the issuers compared in the pair whose before set holds industry A
--                    (issuers_carrying_before), those whose after set holds B and not A, and whose before set did not hold B
--                    (issuers), number at least var industry_rename_min_issuers and at least var industry_rename_min_share of
--                    the carriers. One B per A (most issuers, then the lower key). issuer is null on these rows.
--   issuer_moved     the issuer's industry set changed and is not explained by the pair's renames (its before set with each renamed
--                    A replaced by its B differs from the after set), and neither split_or_merged applies: one industry to another
--                    one, or several to several.
--   issuer_split_or_merged  the same, where one side has one industry and the other several.
-- An issuer whose whole change the renames explain has no row of its own: it is counted in the rename row (issuers). An issuer that
-- followed a rename and also changed otherwise is counted in the rename row and has its own row.
-- label_changed (funds whose label carries an industry part, macro page_heading_key of int_industry_read.label_text): true where
-- the issuer's set of label industry keys differs between the quarters (for rename rows: for any issuer counted in it); null where
-- the issuer has no label part in either quarter. Where a fund's label is cut at the printed headings (slice L), so it changes with
-- the heading by construction.
with pos as (
    select cik, report_date, accession, issuer
        , lower(trim(issuer)) as issuer_key
        , industry_text
        , case when industry_text is not null then {{ page_heading_key('industry_text') }} end as industry_key
        , case when label_text is not null then {{ page_heading_key('label_text') }} end as label_key
    from {{ ref('int_industry_read') }}
    where nullif(trim(issuer), '') is not null
)

, quarters as (
    select cik, report_date, accession
        , lag(report_date) over (partition by cik order by report_date) as previous_report_date
        , lag(accession) over (partition by cik order by report_date) as previous_accession
    from (select cik, report_date, min(accession) as accession from pos group by 1, 2)
)

, comparable as (
    select *
    from quarters
    where previous_report_date is not null
        and date_diff('month', previous_report_date, report_date) <= 3
)

, issuer_industry as (
    select cik, report_date, issuer_key, industry_key
        , min(industry_text) as industry_text
        , count(*) as positions
    from pos
    where industry_key is not null
    group by 1, 2, 3, 4
)

, issuer_quarter as (
    select p.cik, p.report_date, p.issuer_key
        , min(p.issuer) as issuer
        , list(distinct p.label_key order by p.label_key) filter (where p.label_key is not null) as label_keys
    from pos p
    group by 1, 2, 3
)

, issuer_set as (
    select q.cik, q.report_date, q.issuer_key, q.issuer, q.label_keys
        , coalesce(list(i.industry_key order by i.industry_key) filter (where i.industry_key is not null), []) as keys
        , coalesce(list(i.industry_text order by i.industry_key) filter (where i.industry_key is not null), []) as texts
        , coalesce(sum(i.positions), 0) as positions
    from issuer_quarter q
    left join issuer_industry i using (cik, report_date, issuer_key)
    group by 1, 2, 3, 4, 5
)

, compared as (
    -- issuers printed in both quarters of a comparable pair with an industry_text on both sides
    select c.cik, c.report_date, c.previous_report_date, c.accession, c.previous_accession, cur.issuer_key, cur.issuer
        , prev.keys as keys_before, cur.keys as keys_after, prev.texts as texts_before, cur.texts as texts_after
        , prev.positions as positions_before, cur.positions as positions_after
        , case
            when len(coalesce(prev.label_keys, [])) = 0 and len(coalesce(cur.label_keys, [])) = 0 then null
            else coalesce(prev.label_keys, []) <> coalesce(cur.label_keys, [])
          end as label_changed
    from comparable c
    join issuer_set cur on cur.cik = c.cik and cur.report_date = c.report_date
    join issuer_set prev on prev.cik = c.cik and prev.report_date = c.previous_report_date and prev.issuer_key = cur.issuer_key
    where len(prev.keys) > 0 and len(cur.keys) > 0
)

, carriers as (
    select cik, report_date, unnest(keys_before) as key_before, issuer_key
    from compared
)

, carrier_count as (
    select cik, report_date, key_before, count(*) as issuers_carrying_before
    from carriers
    group by 1, 2, 3
)

, followers as (
    -- issuer whose before set holds A and not B, whose after set holds B and not A
    select c.cik, c.report_date, a.key_before, b.key_after, c.issuer_key
    from compared c
    cross join unnest(c.keys_before) as a(key_before)
    cross join unnest(c.keys_after) as b(key_after)
    where not list_contains(c.keys_after, a.key_before)
        and not list_contains(c.keys_before, b.key_after)
)

, rename as (
    select f.cik, f.report_date, f.key_before, f.key_after, count(*) as issuers, any_value(n.issuers_carrying_before) as issuers_carrying_before
    from followers f
    join carrier_count n using (cik, report_date, key_before)
    group by 1, 2, 3, 4
    having count(*) >= {{ var('industry_rename_min_issuers') }}
        and count(*) >= {{ var('industry_rename_min_share') }} * any_value(n.issuers_carrying_before)
    qualify row_number() over (partition by f.cik, f.report_date, f.key_before order by count(*) desc, f.key_after) = 1
)

, mapped as (
    -- each changed issuer's before set with the pair's renames applied
    select c.cik, c.report_date, c.issuer_key
        , list(distinct coalesce(r.key_after, a.key_before) order by coalesce(r.key_after, a.key_before)) as keys_before_renamed
    from compared c
    cross join unnest(c.keys_before) as a(key_before)
    left join rename r on r.cik = c.cik and r.report_date = c.report_date and r.key_before = a.key_before
    where c.keys_before <> c.keys_after
    group by 1, 2, 3
)

, issuer_rows as (
    select c.cik, c.report_date, c.previous_report_date, c.accession, c.previous_accession
        , case when (len(c.keys_before) = 1) <> (len(c.keys_after) = 1) then 'issuer_split_or_merged' else 'issuer_moved' end as change_kind
        , c.issuer, c.issuer_key
        , array_to_string(c.texts_before, ' | ') as industry_before
        , array_to_string(c.texts_after, ' | ') as industry_after
        , array_to_string(c.keys_before, ' | ') as industry_keys_before
        , array_to_string(c.keys_after, ' | ') as industry_keys_after
        , c.positions_before, c.positions_after
        , 1::bigint as issuers
        , null::bigint as issuers_carrying_before
        , c.label_changed
    from compared c
    join mapped m using (cik, report_date, issuer_key)
    where m.keys_before_renamed <> c.keys_after
)

, rename_rows as (
    select r.cik, r.report_date, any_value(c.previous_report_date) as previous_report_date, any_value(c.accession) as accession
        , any_value(c.previous_accession) as previous_accession
        , 'fund_rename' as change_kind
        , null::varchar as issuer, null::varchar as issuer_key
        , min(tb.industry_text) as industry_before
        , min(ta.industry_text) as industry_after
        , r.key_before as industry_keys_before
        , r.key_after as industry_keys_after
        , sum(tb.positions)::bigint as positions_before
        , sum(ta.positions)::bigint as positions_after
        , any_value(r.issuers) as issuers
        , any_value(r.issuers_carrying_before) as issuers_carrying_before
        , bool_or(c.label_changed) as label_changed
    from rename r
    join followers f on f.cik = r.cik and f.report_date = r.report_date and f.key_before = r.key_before and f.key_after = r.key_after
    join compared c on c.cik = f.cik and c.report_date = f.report_date and c.issuer_key = f.issuer_key
    join issuer_industry tb on tb.cik = c.cik and tb.report_date = c.previous_report_date and tb.issuer_key = c.issuer_key
        and tb.industry_key = r.key_before
    join issuer_industry ta on ta.cik = c.cik and ta.report_date = c.report_date and ta.issuer_key = c.issuer_key
        and ta.industry_key = r.key_after
    group by r.cik, r.report_date, r.key_before, r.key_after
)

select * from rename_rows
union all
select * from issuer_rows
