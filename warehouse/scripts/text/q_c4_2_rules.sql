-- C4: class_text rules per fund and source; what they state
select cik, source, count(*) rules
  , count(*) filter (where category is not null) cat, count(*) filter (where lien is not null) lien
  , count(*) filter (where instrument_type is not null) typ, count(*) filter (where issuer_kind is not null) ik
  , count(*) filter (where under_category is not null) cond, count(*) filter (where states_no_class) no_class
  , count(*) filter (where valid_from is not null or valid_to is not null) dated
from int_class_text_rule group by all order by 1,2
