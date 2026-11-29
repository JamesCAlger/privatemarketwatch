-- Text slice L task L7: N6 and N7 run on the LABEL's instrument text (the basis of the brief's first counts, measured on the label alone), per fund,
-- to explain the gap against the published (page-led) instrument. Same word lists (seed name_word), same facts (tagged principal, rate, spread
-- of int_field_normalised and the read rate terms of int_text_rate_read). Published positions only. Read-only.
with lab as (
    select p.accession, p.context_id, right(l.cik, 4) as fund, p.text
    from main.int_label_part p
    join main.int_label l on l.accession = p.accession and l.context_id = p.context_id
    join main.int_label_outcome o on o.accession = p.accession and o.context_id = p.context_id and o.is_published
    where p.part = 'instrument_text' and p.text is not null
)
, hit as (
    select x.accession, x.context_id, x.fund
        , exists (select 1 from main.name_word w where w.word_list = 'debt' and regexp_matches(x.text, '(?i)\b' || w.word || '\b')) as debt_w
        , exists (select 1 from main.name_word w where w.word_list = 'equity' and regexp_matches(x.text, '(?i)\b' || w.word || '\b')) as eq_w
    from lab x
)
, tag as (
    select accession, context_id
        , bool_or(field in ('principal_amount', 'principal_amount_usd', 'interest_rate', 'interest_rate_cash', 'pik_rate', 'spread')
                  and status = 'normalised' and value is not null) as any_fact
        , bool_or(field = 'spread' and status = 'normalised' and value is not null) as tag_spread
    from main.int_field_normalised group by 1, 2
)
, rd as (
    select accession, context_id
        , coalesce(all_in_rate, cash_rate, pik_rate, spread, spread_cash, pik_spread) is not null as any_read
        , coalesce(spread, spread_cash, pik_spread) is not null as read_spread
    from main.int_text_rate_read
)
select h.fund
    , count(*) filter (where h.debt_w) as n6_eval
    , count(*) filter (where h.debt_w and not (coalesce(t.any_fact, false) or coalesce(r.any_read, false))) as n6_fail_label_basis
    , count(*) filter (where h.eq_w and not h.debt_w) as n7_eval
    , count(*) filter (where h.eq_w and not h.debt_w and (coalesce(t.tag_spread, false) or coalesce(r.read_spread, false))) as n7_fail_label_basis
from hit h
left join tag t on t.accession = h.accession and t.context_id = h.context_id
left join rd r on r.accession = h.accession and r.context_id = h.context_id
group by 1 order by 1;
