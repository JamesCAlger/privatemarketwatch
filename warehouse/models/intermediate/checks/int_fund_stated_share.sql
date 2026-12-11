-- Shares a fund states in the prose of a filing, used to check the footnote statuses (text slice F tasks F4 and F6,
-- 2026-12-10). One row per (accession, measure) for which a sentence was found.
-- The sentences are found by the patterns of seed stated_share_pattern (no fund is named there; a pattern is a wording). For
-- each filing and measure: the first text block (stg_filed_text_block, the prose outside tables) that matches a pattern of
-- the measure, and the pattern's captured figure. "First" matters: a filing states the figure for the current period first
-- (the current schedule's footnote, or the first figure of a sentence that gives both periods).
-- stated_pct: the figure as printed, in percent. stated_decimals: how many decimals it is printed with (the tolerance of
-- the check is half a unit of the last printed digit). denominator: what the fund says the share is of.
-- A fund that states no such sentence, or states it only inside a table, has no row: its statuses rest on the link's own
-- checks. Nothing here says the stated figure is right; it is the fund's own number.
with hit as (
    select
        b.accession, p.measure, p.denominator, p.pattern_id, b.block_index
        , regexp_extract(b.text, p.pattern, 1) as figure
    from {{ ref('stg_filed_text_block') }} b
    join {{ ref('stated_share_pattern') }} p on regexp_matches(b.text, p.pattern)
)

, first_hit as (
    select *
    from hit
    qualify row_number() over (partition by accession, measure order by block_index, pattern_id) = 1
)

select
    h.accession
    , h.measure
    , f.cik
    , f.document_period_end_date as report_date
    , h.denominator
    , h.pattern_id
    , h.block_index
    , cast(h.figure as double) as stated_pct
    , case when position('.' in h.figure) > 0 then length(h.figure) - position('.' in h.figure) else 0 end as stated_decimals
from first_hit h
join {{ ref('stg_filed_filing') }} f on f.accession = h.accession
