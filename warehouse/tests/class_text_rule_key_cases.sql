-- Text slice C task C4 fix round 1 (ruling 20): the class rule key (macro class_text_rule_key) changes with the rule's mapped values and
-- not with its id, evidence or note. Invented rules; returns every case that does not hold. Ceiling 0, error.
--   same      two rows that differ only in rule_id, note and evidence: equal keys (FALSE POSITIVE guard: a reworded note is not a remap)
--   remapped  the same text with a different category, lien, type, issuer kind or condition: a different key each
--   order     the condition list in another order: equal keys
with r as (
    select * from (values
        ('a', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'lp_or_llc_interest', null, null::varchar[], 'note 1', 'ev 1'),
        ('b', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'lp_or_llc_interest', null, null::varchar[], 'note 2', 'ev 2'),
        ('c', '1', 'instrument_text', 'lp interest', 'fund_interest', null, 'lp_or_llc_interest', null, null::varchar[], 'note 1', 'ev 1'),
        ('d', '1', 'instrument_text', 'lp interest', 'equity_unspecified', 'first_lien', 'lp_or_llc_interest', null, null::varchar[], '', ''),
        ('e', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'units', null, null::varchar[], '', ''),
        ('f', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'lp_or_llc_interest', 'fund_vehicle', null::varchar[], '', ''),
        ('g', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'lp_or_llc_interest', null, ['structured_debt', 'structured_equity']::varchar[], '', ''),
        ('h', '1', 'instrument_text', 'lp interest', 'equity_unspecified', null, 'lp_or_llc_interest', null, ['structured_equity', 'structured_debt']::varchar[], '', '')
    ) t(rule_id, cik, source, text_key, category, lien, instrument_type, issuer_kind, under_category, note, evidence)
)

, k as (
    select r.rule_id, {{ class_text_rule_key('r') }} as rule_key
    from (select *, null::date as valid_from, null::date as valid_to from r) r
)

select 'same' as problem from k a, k b where a.rule_id = 'a' and b.rule_id = 'b' and a.rule_key <> b.rule_key
union all
select 'remapped ' || x.rule_id from k a, k x where a.rule_id = 'a' and x.rule_id in ('c', 'd', 'e', 'f', 'g') and a.rule_key = x.rule_key
union all
select 'order' from k g, k h where g.rule_id = 'g' and h.rule_id = 'h' and g.rule_key <> h.rule_key
