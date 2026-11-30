-- C4: the heading rules (all five funds) and the categories' takes_lien
select r.cik, r.text_printed, r.category, r.lien, r.instrument_type, r.issuer_kind, r.states_no_class, c.takes_lien, c.parent
from int_class_text_rule r left join class_category c on c.value = r.category
where r.source = 'heading' order by 1, 2
