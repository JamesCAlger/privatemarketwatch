-- Text slice L task L6: the unit keys of the name worklist are a function of the sorted keys only, so they are the same on every build. Returns
-- a row for: a key listed twice; a key that is not the first 16 hex characters of md5(kind | fund | key_a | key_b | family); a label_unparsed unit
-- of int_text_name_unit_label (the keys the members carry) that the worklist lacks or holds under another key; and a member whose unit is not
-- in int_text_name_unit_label. Ceiling 0: any row is a key that changed or a unit that was lost.
select unit_key, 'duplicate' as problem from {{ ref('int_text_name_worklist') }} group by 1 having count(*) > 1
union all
select unit_key, 'key_is_not_the_hash_of_its_keys'
from {{ ref('int_text_name_worklist') }}
where unit_key <> substr(md5(concat_ws('|', unit_kind, cik, key_a, key_b, family)), 1, 16)
union all
select u.unit_key, 'unit_label_not_in_worklist'
from {{ ref('int_text_name_unit_label') }} u
left join {{ ref('int_text_name_worklist') }} w on w.unit_key = u.unit_key and w.unit_kind = 'label_unparsed'
where w.unit_key is null
union all
select m.unit_key, 'member_without_unit'
from {{ ref('int_text_name_unit_member') }} m
left join {{ ref('int_text_name_unit_label') }} u on u.unit_key = m.unit_key
where u.unit_key is null
