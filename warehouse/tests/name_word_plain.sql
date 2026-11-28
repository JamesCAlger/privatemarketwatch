-- Text slice L task L7: the word seed holds plain lower-case letters only (the words are put into a regular expression between word
-- boundaries; a dot, bracket or space would change what they match), each word is in one list only, and word_id is list_word.
-- Ceiling 0.
select word_id, 'not plain lower-case letters' as problem
from {{ ref('name_word') }}
where not regexp_full_match(word, '[a-z]+')
union all
select word_id, 'word_id is not list_word'
from {{ ref('name_word') }}
where word_id <> word_list || '_' || word
union all
select word, 'word in two lists'
from {{ ref('name_word') }}
group by word having count(distinct word_list) > 1
union all
select word_id, 'empty reason'
from {{ ref('name_word') }}
where trim(coalesce(reason, '')) = ''
