select 'lines' as what, evidence_kind as detail, count(*) as n from int_commitment_line group by all
union all
select 'K1 ' || result, coalesce(reason, ''), count(*) from int_text_class_constraint
where constraint_name = 'K1' and cik = '0001287750' group by all
union all
select 'N6 ' || result, coalesce(reason, ''), count(*) from int_text_name_constraint
where constraint_name = 'N6_debt_instrument_facts' and cik = '0001287750' group by all
order by 1, 2
