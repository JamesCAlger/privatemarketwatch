-- Text slice L task L6 (2026-11-28): the LADDER of checks on each PROPOSED label_split rule of the agent run, one proposal at a time. A measurement
-- the owner reads; nothing is published from it. int_text_name_proposal_verdict (fix round 1) reads this model and adds the one check that compares
-- proposals with each other (conflicts_with_accepted). One row per (run_id, unit_key): the unit's two proposals (answer options in forward and
-- reversed order). Slice R's equivalent is int_text_proposal_verdict.
--
-- verdict, the first that applies:
--   invalid_reply               neither order gave a valid reply (answer missing in both): the unit still gets a row (fix round 1).
--   cannot_tell                 neither order answered `rule` (cannot_tell, or one reply missing).
--   unstable                    one order answered `rule` and the other did not.
--   loader_refused              the readings loader (or the regular expression engine) refused a rule (loader_ok false); decided by
--                               proposals_to_seeds.py, so a rule that would not load never reaches a wrapper.
--   rule_unusable               both orders answered `rule`, the loader accepted them, but a rule is empty, has no parts or its unit is not a
--                               proposable unit of the worklist.
--   cases_fail                  check (a): in some order a match case does not fit or cuts differently from the case, a no_match case fits, or
--                               the order has no match case or no no_match case.
--   rebuild_fails               check (b): in some order a core of the unit does not fit the pattern, or does not rebuild (a part drops
--                               characters). Every core of the unit is tested.
--   page_disagrees              check (c): in some order the proposed issuer differs from the printed issuer on at least one position of the
--                               unit, or the printed page has an instrument on a position and the proposed instrument differs or the pattern
--                               yields none (fix round 1: on every row where the page has the part). Every quarter apart
--                               (quarters_page_differ lists them); one quarter with a difference is enough to reject.
--   page_covers_too_few         the printed page has an issuer for less than var name_verdict_min_page_share of the unit's positions (the page
--                               check would then cover too little of the unit; the owner sees it).
--   would_break_other_labels    check (e): in some order the pattern also fits a label of the fund that a fund rule already reads (ambiguous),
--                               does not fit a label the global default reads inside the rule's dates (they would become unparsed), or newly
--                               fits a label that is unparsed for another reason, outside the unit (fix round 1: it changes that label too).
--   runs_differ                 check (d): the two patterns cut some core of the unit differently (the patterns themselves may differ).
--   accepted_by_check           every check above holds in both orders.
-- owner_acceptance: for accepted_by_check always 'needed' (name patterns need the owner's acceptance once per fund and format; the grade of a rule
-- written to a wrapper is untested until the owner says so); null otherwise.
-- pattern, parts_json, separators_json, valid_from, valid_to, format_name: the forward run's rule, the one a wrapper would carry.
-- Agreement with the page is consistency, not correctness: a pattern that agrees on every row can still cut in a place no person would; no page
-- was read by a person. A pattern can agree with the page on the rows of its own unit and be wrong on the next quarter's labels (the dates it
-- carries stop at the unit's last quarter).
{% set min_share = var('name_verdict_min_page_share') %}
with rule as (
    select run_id, unit_key
        , max(answer) filter (where run_order = 'fwd') as answer_fwd
        , max(answer) filter (where run_order = 'rev') as answer_rev
        , bool_or(usable) filter (where run_order = 'fwd') as usable_fwd
        , bool_or(usable) filter (where run_order = 'rev') as usable_rev
        , bool_and(loader_ok) filter (where answer = 'rule') as loader_ok
        , max(pattern) filter (where run_order = 'fwd') as pattern
        , max(to_json(parts)::varchar) filter (where run_order = 'fwd') as parts_json
        , max(to_json(separators)::varchar) filter (where run_order = 'fwd') as separators_json
        , max(cik) as cik
        , max(valid_from) as valid_from
        , max(valid_to) as valid_to
        , max(format_name) as format_name
    from {{ ref('int_text_name_proposal_rule') }}
    group by 1, 2
)

, cases as (
    select run_id, unit_key
        , bool_and(n_match > 0 and n_no_match > 0 and n_match_ok = n_match and n_no_match_ok = n_no_match) as cases_ok
        , count(*) as orders_with_cases
    from {{ ref('int_text_name_proposal_case') }}
    group by 1, 2
)

, unit_size as (
    select unit_key, count(distinct core) as cores, count(*) as positions
    from {{ ref('int_text_name_unit_member') }}
    group by 1
)

, fit as (
    select run_id, unit_key
        , bool_and(fits and rebuilds) as all_rebuild
        , count(*) filter (where run_order = 'fwd' and not (fits and rebuilds)) as not_rebuilt_fwd
        , count(*) filter (where run_order = 'rev' and not (fits and rebuilds)) as not_rebuilt_rev
    from {{ ref('int_text_name_proposal_fit') }}
    group by 1, 2
)

, fit_pair as (
    select f.run_id, f.unit_key
        , count(*) filter (where f.fits is distinct from r.fits
            or f.p_issuer is distinct from r.p_issuer or f.p_instrument_text is distinct from r.p_instrument_text
            or f.p_rate_text is distinct from r.p_rate_text or f.p_maturity_text is distinct from r.p_maturity_text) as cores_cut_differently
    from {{ ref('int_text_name_proposal_fit') }} f
    join {{ ref('int_text_name_proposal_fit') }} r
        on r.run_id = f.run_id and r.unit_key = f.unit_key and r.core = f.core and f.run_order = 'fwd' and r.run_order = 'rev'
    group by 1, 2
)

, page as (
    select run_id, unit_key
        , sum(page_issuer_rows) filter (where run_order = 'fwd') as page_issuer_rows
        , sum(issuer_differ + instrument_differ) as page_differ_rows
        , sum(instrument_compared) filter (where run_order = 'fwd') as instrument_compared
        , string_agg(distinct cast(report_date as varchar), ',' order by cast(report_date as varchar))
            filter (where issuer_differ + instrument_differ > 0) as quarters_page_differ
    from {{ ref('int_text_name_proposal_page') }}
    group by 1, 2
)

, brk as (
    select run_id, unit_key, sum(ambiguous_labels + new_no_fit_labels + unparsed_other_labels) as broken_labels
        , sum(ambiguous_cores) as ambiguous_cores, sum(new_no_fit_cores) as new_no_fit_cores
    from {{ ref('int_text_name_proposal_break') }}
    group by 1, 2
)

, v as (
    select
        r.run_id, r.unit_key, r.cik
        , case
            when coalesce(r.answer_fwd, 'missing') = 'missing' and coalesce(r.answer_rev, 'missing') = 'missing' then 'invalid_reply'
            when coalesce(r.answer_fwd, '') <> 'rule' and coalesce(r.answer_rev, '') <> 'rule' then 'cannot_tell'
            when (coalesce(r.answer_fwd, '') = 'rule') <> (coalesce(r.answer_rev, '') = 'rule') then 'unstable'
            when not coalesce(r.loader_ok, true) then 'loader_refused'
            when not coalesce(r.usable_fwd, false) or not coalesce(r.usable_rev, false) then 'rule_unusable'
            when not coalesce(c.cases_ok, false) or coalesce(c.orders_with_cases, 0) < 2 then 'cases_fail'
            when not coalesce(f.all_rebuild, false) then 'rebuild_fails'
            when coalesce(pg.page_differ_rows, 0) > 0 then 'page_disagrees'
            when coalesce(pg.page_issuer_rows, 0) < {{ min_share }} * u.positions then 'page_covers_too_few'
            when coalesce(b.broken_labels, 0) > 0 then 'would_break_other_labels'
            when coalesce(fp.cores_cut_differently, 0) > 0 then 'runs_differ'
            else 'accepted_by_check'
          end as verdict
        , r.answer_fwd, r.answer_rev
        , u.cores as unit_cores, u.positions as unit_positions
        , coalesce(c.cases_ok, false) as cases_ok
        , coalesce(f.not_rebuilt_fwd, 0) as cores_not_rebuilt_fwd, coalesce(f.not_rebuilt_rev, 0) as cores_not_rebuilt_rev
        , coalesce(pg.page_issuer_rows, 0) as page_issuer_rows
        , coalesce(pg.page_differ_rows, 0) as page_differ_rows
        , pg.quarters_page_differ
        , coalesce(b.broken_labels, 0) as broken_labels
        , coalesce(fp.cores_cut_differently, 0) as cores_cut_differently
        , r.pattern, r.parts_json, r.separators_json, r.valid_from, r.valid_to, r.format_name
    from rule r
    left join unit_size u on u.unit_key = r.unit_key
    left join cases c on c.run_id = r.run_id and c.unit_key = r.unit_key
    left join fit f on f.run_id = r.run_id and f.unit_key = r.unit_key
    left join fit_pair fp on fp.run_id = r.run_id and fp.unit_key = r.unit_key
    left join page pg on pg.run_id = r.run_id and pg.unit_key = r.unit_key
    left join brk b on b.run_id = r.run_id and b.unit_key = r.unit_key
)

select *, case when verdict = 'accepted_by_check' then 'needed' end as owner_acceptance
from v
