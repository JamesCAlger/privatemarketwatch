-- Text slice C task C5 (2026-11-29): the freshness listing. Where the printed page and the XBRL label drift apart between a fund's
-- consecutive quarters. A listing only: it changes no value and does not say which side is stale. Keyed on TEXT, not on a position
-- (the warehouse matches no position across quarters, and this model builds none): a text key can sit on several positions in one
-- quarter, so the SET of values under the key in the previous quarter is compared with the set in this quarter and a row is
-- written only when the two sets differ.
-- Kinds (field in brackets):
--   page_class_changed_label_same   same filed label text in q-1 and q; the class the PAGE gives (cell, heading or role, never the
--                                   label fallback) differs  [category, lien, instrument_type]
--   label_class_changed_page_same   same printed issuer and instrument text; the class the LABEL gives differs  [category, lien, instrument_type]
--   page_text_changed_label_same    same filed label text; the printed instrument text differs  [text]
--   label_text_changed_page_same    same printed issuer and instrument text; the label's instrument part differs  [text]
-- The label's instrument part is other_value on the page row of int_text_name_read (the name read keeps the label's text there, as
-- normalised by the read; a label_only row exists only where the page has no value, so it has no printed key).
-- Previous quarter = the fund's previous report date present in the read. A gap of more than one quarter is not comparable: no row.
-- A row needs a value on both sides (a side with no value is a coverage change, not a drift). key_is_unique: one position under the
-- key in both quarters; the other rows can be a position added or removed under the same text.
-- Columns: cik, report_date, previous_report_date, kind, field, key_text, values_before, values_after (sorted, joined with ' | '),
-- positions_before, positions_after, key_is_unique.
-- Agreement or drift here is a statement about texts the same filer typed, not about which is right. No page was read by a person.
-- Read side only: no path to corrections or production (pytests/test_text_models_no_production.py).
with pos as (
    select distinct accession, context_id, cik, report_date
    from {{ ref('int_text_class_read') }}
    where is_published
),

quarters as (
    select cik, report_date
        , lag(report_date) over (partition by cik order by report_date) as previous_report_date
    from (select distinct cik, report_date from pos)
),

comparable as (
    select cik, report_date, previous_report_date
    from quarters
    where previous_report_date is not null
        and date_diff('month', previous_report_date, report_date) <= 3
),

fields as (
    select unnest(['category', 'lien', 'instrument_type']) as field
),

lbl as (
    select p.cik, p.report_date, p.accession, p.context_id, nullif(trim(l.label_filed), '') as label_text
    from pos as p
    inner join {{ ref('int_label') }} as l using (accession, context_id)
),

nm as (
    select accession, context_id
        , max(nullif(trim(value), '')) filter (where part = 'issuer' and source = 'page') as page_issuer
        , max(nullif(trim(value), '')) filter (where part = 'instrument_text' and source = 'page') as page_instrument
        , max(nullif(trim(other_value), '')) filter (where part = 'instrument_text' and source = 'page') as label_instrument
    from {{ ref('int_text_name_read') }}
    where part in ('issuer', 'instrument_text')
    group by 1, 2
),

printed as (
    select p.cik, p.report_date, p.accession, p.context_id
        , nm.page_issuer || ' | ' || nm.page_instrument as printed_key
        , nm.page_instrument, nm.label_instrument
    from pos as p
    inner join nm using (accession, context_id)
    where nm.page_issuer is not null and nm.page_instrument is not null
),

page_cls as (
    select accession, context_id, field, value
    from {{ ref('int_text_class_read') }}
    where is_published and source in ('cell', 'heading', 'role') and value is not null
        and field in ('category', 'lien', 'instrument_type')
),

label_cls as (
    select accession, context_id, field, value
    from {{ ref('int_text_class_source') }}
    where source = 'label' and value is not null and field in ('category', 'lien', 'instrument_type')
),

obs as (
    -- kind 1
    select l.cik, l.report_date, 'page_class_changed_label_same' as kind, f.field, l.label_text as key_text
        , l.accession || '/' || l.context_id as position_id, c.value
    from lbl as l
    cross join fields as f
    left join page_cls as c on c.accession = l.accession and c.context_id = l.context_id and c.field = f.field
    where l.label_text is not null
    union all
    -- kind 2
    select p.cik, p.report_date, 'label_class_changed_page_same', f.field, p.printed_key
        , p.accession || '/' || p.context_id, c.value
    from printed as p
    cross join fields as f
    left join label_cls as c on c.accession = p.accession and c.context_id = p.context_id and c.field = f.field
    union all
    -- kind 3
    select l.cik, l.report_date, 'page_text_changed_label_same', 'text', l.label_text
        , l.accession || '/' || l.context_id, nm.page_instrument
    from lbl as l
    inner join nm using (accession, context_id)
    where l.label_text is not null
    union all
    -- kind 4
    select cik, report_date, 'label_text_changed_page_same', 'text', printed_key
        , accession || '/' || context_id, label_instrument
    from printed
),

grouped as (
    select cik, report_date, kind, field, key_text
        , list_sort(list_distinct(list(value) filter (where value is not null))) as vals
        , count(distinct position_id) as positions
    from obs
    group by 1, 2, 3, 4, 5
)

select cur.cik
    , cur.report_date
    , cmp.previous_report_date
    , cur.kind
    , cur.field
    , cur.key_text
    , array_to_string(prev.vals, ' | ') as values_before
    , array_to_string(cur.vals, ' | ') as values_after
    , prev.positions as positions_before
    , cur.positions as positions_after
    , prev.positions = 1 and cur.positions = 1 as key_is_unique
from grouped as cur
inner join comparable as cmp on cmp.cik = cur.cik and cmp.report_date = cur.report_date
inner join grouped as prev
    on prev.cik = cur.cik and prev.report_date = cmp.previous_report_date
    and prev.kind = cur.kind and prev.field = cur.field and prev.key_text = cur.key_text
where len(prev.vals) > 0 and len(cur.vals) > 0 and prev.vals <> cur.vals
