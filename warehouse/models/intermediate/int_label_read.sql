-- Text slice L task L3 (2026-11-27), the reading of each label: which label_split rule reads it and on what text.
-- One row per (accession, context_id) of int_label. int_label_part and int_label_outcome both read this model so the
-- rule choice is made once.
--
-- core            the label with the decorations int_label TOOK cut out (controller ruling 13): the row number, the
--                 affiliation segment together with the pipe that leads it, and the marker phrase, at the positions
--                 int_label located them. A row number int_label HELD (the page prints it as part of the name) is not
--                 cut out, so it stays in the core. The end of the core is trimmed; nothing else is changed.
-- removed         the cut-out segments as (core_start, len): the removed text sat immediately before core character
--                 core_start. int_label_part uses it to carry a position in the core back to a position in the label.
-- Rule choice (controller ruling 1): a fund rule COVERS a label when the label's period end is inside its dates; the
-- label FITS it when the rule's pattern matches the whole core. status:
--   fund       exactly one covering rule fits: that rule reads the label (rule_id).
--   default    no fund rule covers the date and the global default (seed label_split_default) fits.
--   unparsed   a fund rule covers the date and none fits (no_fit) or two fit (ambiguous), or the core is empty and the
--              default cannot fit (empty_core), or a rule whose pattern names a part `head` fits but the head cannot
--              be cut at the printed headings (head_not_cut). It is read as the whole label an issuer through the
--              default rule (rule_id is the default's); the consumer grades it untested.
-- The head: a rule that names a part `head` says the label begins with the headings printed above the position. The
-- head is cut at heading level 1 and then heading level 0 of int_position_heading (exact text, the text must be
-- followed by white space); what remains is the issuer. Level 0 is optional (a brand left out of the label when it is
-- the company). Level 1 is required. Where the head does not start with the level 1 text, no cut is guessed.
-- Nothing about a fund is written here: what differs per fund is the rule row (its dates, pattern and part names).
-- Agreement with the page is consistency, not correctness. No page was read by a person.
with lab as (
    select
        l.accession
        , l.context_id
        , l.cik
        , l.report_date
        , l.label
        , l.row_number_start
        , l.row_number_end
        , l.marker_start
        , l.marker_end
        , l.affiliation_end
        , case when l.affiliation_start is not null then
              l.affiliation_start
              - (length(substr(l.label, 1, l.affiliation_start - 1))
                 - length(regexp_replace(substr(l.label, 1, l.affiliation_start - 1), '\s*\|\s*$', '')))
          end as affiliation_cut_start
    from {{ ref('int_label') }} l
)

, seg_all as (
    select accession, context_id, row_number_start as s, row_number_end as e from lab where row_number_start is not null
    union all
    select accession, context_id, affiliation_cut_start, affiliation_end from lab where affiliation_cut_start is not null
    union all
    select accession, context_id, marker_start, marker_end from lab where marker_start is not null
)

, seg_ord as (
    select
        accession
        , context_id
        , s
        , e
        , coalesce(lag(e) over (partition by accession, context_id order by s), 0) as prev_e
        , coalesce(sum(e - s + 1) over (partition by accession, context_id order by s
                                        rows between unbounded preceding and 1 preceding), 0) as prior_len
    from seg_all
)

, kept as (
    select accession, context_id, prev_e + 1 as cs, s - 1 as ce from seg_ord
    union all
    select accession, context_id, max(e) + 1, 1000000 from seg_all group by 1, 2
    union all
    select l.accession, l.context_id, 1, 1000000 from lab l
    where not exists (select 1 from seg_all a where a.accession = l.accession and a.context_id = l.context_id)
)

, core as (
    select
        l.accession
        , l.context_id
        , regexp_replace(
            string_agg(substr(l.label, k.cs, greatest(k.ce - k.cs + 1, 0)), '' order by k.cs), '\s+$', '') as core
    from lab l
    join kept k on k.accession = l.accession and k.context_id = l.context_id
    group by 1, 2
)

, removed as (
    select
        accession
        , context_id
        , list(struct_pack(core_start := s - prior_len, len := e - s + 1) order by s) as removed
    from seg_ord
    group by 1, 2
)

, fund_rule as (
    select
        rule_id
        , cik
        , valid_from
        , valid_to
        , json_extract_string(parameter, '$.pattern') as pattern
        , json_extract_string(parameter, '$.source_grade') as grade
        , from_json(json_extract(parameter, '$.parts'), '["VARCHAR"]') as parts
    from {{ ref('stg_reading_rule') }}
    where action = 'label_split'
)

, default_rule as (
    select rule_id, pattern, grade from {{ ref('label_split_default') }}
)

, fit as (
    select
        l.accession
        , l.context_id
        , c.core
        , count(r.rule_id) as n_cover
        , count(r.rule_id) filter (where regexp_full_match(c.core, r.pattern)) as n_fit
        , min(r.rule_id) filter (where regexp_full_match(c.core, r.pattern)) as fit_rule_id
        , min(r.rule_id) as covering_rule_id
    from lab l
    join core c on c.accession = l.accession and c.context_id = l.context_id
    left join fund_rule r
        on r.cik = l.cik
        and (r.valid_from is null or l.report_date >= r.valid_from)
        and (r.valid_to is null or l.report_date <= r.valid_to)
    group by 1, 2, 3
)

, head_text as (
    -- the head of a label read by a rule that names a part `head`, and the printed headings above its position
    select
        f.accession
        , f.context_id
        , nullif({{ label_group('f.core', 'r.pattern', "coalesce(list_position(r.parts, 'head'), 0)") }}, '') as head
        , trim(h1.text) as h1
        , trim(h0.text) as h0
    from fit f
    join fund_rule r on r.rule_id = f.fit_rule_id
    left join {{ ref('int_position_heading') }} h1
        on h1.accession = f.accession and h1.context_id = f.context_id and h1.heading_level = 1
    left join {{ ref('int_position_heading') }} h0
        on h0.accession = f.accession and h0.context_id = f.context_id and h0.heading_level = 0
    where f.n_fit = 1 and coalesce(list_position(r.parts, 'head'), 0) > 0
)

, head_cut as (
    select
        accession
        , context_id
        , head
        , case when h1_ok then h1 end as head_h1
        , case when h1_ok and h0_ok then h0 end as head_h0
        , case when h1_ok and h0_ok then ltrim(substr(rest1, length(h0) + 1))
               when h1_ok then rest1 end as head_issuer
    from (
        select
            *
            , h1 is not null and h1 <> '' and head is not null and starts_with(head, h1)
              and regexp_matches(substr(head, length(h1) + 1), '^\s+\S') as h1_ok
            , ltrim(substr(head, length(h1) + 1)) as rest1
            , h0 is not null and h0 <> '' and starts_with(ltrim(substr(head, length(h1) + 1)), h0)
              and regexp_matches(substr(ltrim(substr(head, length(h1) + 1)), length(h0) + 1), '^\s+\S') as h0_ok
        from head_text
    ) t
)

select
    l.accession
    , l.context_id
    , l.cik
    , l.report_date
    , l.label
    , f.core
    , coalesce(rm.removed, []::STRUCT(core_start BIGINT, len BIGINT)[]) as removed
    , f.covering_rule_id
    , case
        when f.n_cover > 0 and f.n_fit = 1
             and (hc.accession is null or coalesce(hc.head_issuer, '') <> '') then 'fund'
        when f.n_cover = 0 and regexp_full_match(f.core, d.pattern) then 'default'
        else 'unparsed'
      end as status
    , case
        when f.n_cover > 0 and f.n_fit = 0 then 'no_fit'
        when f.n_fit > 1 then 'ambiguous'
        when f.n_cover > 0 and f.n_fit = 1 and hc.accession is not null and coalesce(hc.head_issuer, '') = ''
            then 'head_not_cut'
        when f.n_cover = 0 and not regexp_full_match(f.core, d.pattern) then 'empty_core'
      end as unparsed_reason
    , case
        when f.n_cover > 0 and f.n_fit = 1 and (hc.accession is null or coalesce(hc.head_issuer, '') <> '')
            then f.fit_rule_id
        else d.rule_id
      end as rule_id
    , case
        when f.n_cover > 0 and f.n_fit = 1 and (hc.accession is null or coalesce(hc.head_issuer, '') <> '')
            then r.grade
        else d.grade
      end as grade
    , hc.head
    , hc.head_h1
    , hc.head_h0
    , hc.head_issuer
from lab l
join fit f on f.accession = l.accession and f.context_id = l.context_id
cross join default_rule d
left join removed rm on rm.accession = l.accession and rm.context_id = l.context_id
left join fund_rule r on r.rule_id = f.fit_rule_id
left join head_cut hc on hc.accession = l.accession and hc.context_id = l.context_id
