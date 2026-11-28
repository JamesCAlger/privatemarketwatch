-- Text slice L task L6 (2026-11-28), check (c): the proposed parts against the printed page, ONE ROW PER QUARTER. One row per (run_id,
-- unit_key, run_order, report_date) for every usable proposal and the positions of its unit (int_text_name_unit_member).
-- The page's issuer and instrument (int_page_name_cell) are compared with the part the proposed pattern cuts from the position's core, both
-- normalised as in the name read (macros name_norm and name_difference: trailing footnote marks removed, white space made one space, nothing
-- else); only `agree` counts as agreement, a difference in case or punctuation is a disagreement.
-- positions                positions of the unit in the quarter.
-- page_issuer_rows         positions with a printed issuer.
-- issuer_agree, issuer_differ   of those, where the proposed issuer equals the page's / does not (a position whose core does not fit the pattern has
--                          no proposed issuer and counts as differ).
-- instrument_compared, instrument_differ   positions where the page has an instrument AND the pattern has an instrument part and fits; differ is
--                          the number of those where they are not equal. A page instrument the pattern gives no part for is not compared (the
--                          label need not carry what the page does); the page leads, so the page's value is what is published.
-- The page text was NOT in the bundle the agent saw (int_text_name_bundle), so agreement is a check on the pattern and not a copy of the page.
-- Agreement with the page is consistency, not correctness: both are typed by the same filer and no page was read by a person.
{% set mark = name_mark_pattern() %}
with rule as (
    select run_id, unit_key, run_order, pattern, parts from {{ ref('int_text_name_proposal_rule') }} where usable
)

, pos as (
    select m.unit_key, m.accession, m.context_id, m.report_date, m.core
        , nullif({{ name_norm('c.issuer_text', mark) }}, '') as page_issuer
        , nullif({{ name_norm('c.instrument_text', mark) }}, '') as page_instrument
    from {{ ref('int_text_name_unit_member') }} m
    left join {{ ref('int_page_name_cell') }} c on c.accession = m.accession and c.context_id = m.context_id
)

, cut as (
    select r.run_id, r.unit_key, r.run_order, p.report_date, p.page_issuer, p.page_instrument
        , nullif({{ name_norm(name_rule_part('p.core', 'r.pattern', 'r.parts', 'issuer'), mark) }}, '') as new_issuer
        , nullif({{ name_norm(name_rule_part('p.core', 'r.pattern', 'r.parts', 'instrument_text'), mark) }}, '') as new_instrument
    from rule r
    join pos p on p.unit_key = r.unit_key
)

select
    run_id, unit_key, run_order, report_date
    , count(*) as positions
    , count(*) filter (where page_issuer is not null) as page_issuer_rows
    , count(*) filter (where page_issuer is not null and new_issuer is not null and {{ name_difference('page_issuer', 'new_issuer') }} = 'agree') as issuer_agree
    , count(*) filter (where page_issuer is not null
                       and (new_issuer is null or {{ name_difference('page_issuer', 'new_issuer') }} <> 'agree')) as issuer_differ
    , count(*) filter (where page_instrument is not null and new_instrument is not null) as instrument_compared
    , count(*) filter (where page_instrument is not null and new_instrument is not null
                       and {{ name_difference('page_instrument', 'new_instrument') }} <> 'agree') as instrument_differ
from cut
group by 1, 2, 3, 4
