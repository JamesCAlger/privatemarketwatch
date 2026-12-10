-- Text slice F task F0b (2026-12-10): does parser version 4 give every tagged footnote its printed label? Read only; reads the
-- version 4 Parquet files directly (path relative to the warehouse folder), no dbt model.
-- Label = a bracketed number, letter pair or asterisks. Two places, in this order:
--   prefix          the text printed before the footnote in its own block is exactly a label ('(9)')
--   block_before    else the text block just before the footnote's first text block is exactly a label (Apollo's layout)
-- Statement 1: counts per fund. Statement 2: the footnotes with no label, by what stands before them.
-- Statement 3: untagged printed footnotes: text blocks that start with a label, hold no tagged footnote, and are not
-- themselves a bare label, counted only where a tagged footnote's block is within 3 blocks (so prose elsewhere is not counted).
create or replace temp view fn as
select f.cik, n.accession, n.footnote_id, n.footnote_index, n.prev_table_index, n.prefix_text, n.text
from read_parquet('data/filed_v4/*/*/footnote.parquet', hive_partitioning = false, union_by_name = true) n
join read_parquet('data/filed_v4/*/*/filing.parquet', hive_partitioning = false, union_by_name = true) f using (accession)
;
create or replace temp view tb as
select accession, block_index, prev_table_index, text, footnote_ids, has_inner_blocks
from read_parquet('data/filed_v4/*/*/text_block.parquet', hive_partitioning = false, union_by_name = true)
;
create or replace temp view fn_block as
select accession, u.footnote_id, min(block_index) as block_index
from tb, unnest(footnote_ids) as u (footnote_id)
group by all
;
create or replace temp view labelled as
select fn.*
    , fb.block_index
    , regexp_extract(fn.prefix_text, '^\(?\s*([0-9]{1,3}|[a-z]{1,2}|\*{1,4})\s*\)?\.?$', 1) as label_prefix
    , regexp_extract(coalesce(b.text, ''), '^\(?\s*([0-9]{1,3}|[a-z]{1,2}|\*{1,4})\s*\)?\.?$', 1) as label_before
    , b.text as block_before_text
from fn
left join fn_block fb on fb.accession = fn.accession and fb.footnote_id = fn.footnote_id
left join tb b on b.accession = fn.accession and b.block_index = fb.block_index - 1
;
select cik, count(*) as footnotes, count(distinct accession) as filings
    , count(*) filter (where label_prefix <> '') as from_prefix
    , count(*) filter (where label_prefix = '' and label_before <> '') as from_block_before
    , count(*) filter (where label_prefix = '' and label_before = '') as no_label
    , count(*) filter (where block_index is null) as in_no_text_block
    , count(*) filter (where prev_table_index is null) as before_any_table
from labelled group by 1 order by 1
;
select cik, case when prefix_text = '' then '(empty)' else substr(regexp_replace(prefix_text, '[0-9]+', '#', 'g'), 1, 60) end as prefix_shape
    , count(*) as n, count(distinct accession) as filings, min(substr(coalesce(block_before_text, ''), 1, 50)) as a_block_before
    , min(substr(text, 1, 70)) as a_footnote
from labelled where label_prefix = '' and label_before = ''
group by 1, 2 order by 1, 3 desc
;
select f.cik, count(*) as untagged_label_blocks, count(distinct t.accession) as filings, min(substr(t.text, 1, 90)) as example
from tb t
join read_parquet('data/filed_v4/*/*/filing.parquet', hive_partitioning = false, union_by_name = true) f using (accession)
where len(t.footnote_ids) = 0
  and regexp_matches(t.text, '^\(\s*([0-9]{1,3}|[a-z]{1,2})\s*\)\s*\S')
  and exists (select 1 from fn_block fb where fb.accession = t.accession and abs(fb.block_index - t.block_index) <= 3)
group by 1 order by 1
