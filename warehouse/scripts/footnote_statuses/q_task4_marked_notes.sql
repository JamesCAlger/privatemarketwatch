-- Task 4 step 3b: what the footnotes say that give the marked_not_in_table positions their status (the unfunded or undrawn footnote of each
-- position, first 110 characters), and whether the instrument is a loan or an equity-like holding. Counts are positions.
create temp table pos as
select d.cik, d.accession, d.context_id, d.company_key, o.instrument_text
    , regexp_matches(lower(coalesce(o.instrument_text, '')), 'equity|units|stock|shares|partnership|warrant|certificate|interest|preferred|common') as equity_like
from int_commitment_table_detail d join int_observation o on o.accession = d.accession and o.context_id = d.context_id
where d.group_id = 'marked_not_in_table';
select p.cik, p.equity_like, left(t.text, 110) as note, count(distinct p.accession || p.context_id) as positions
from pos p
join int_position_status s on s.accession = p.accession and s.context_id = p.context_id and s.status_code in ('unfunded', 'undrawn')
join int_footnote_printed t on t.accession = s.accession and list_contains(s.footnote_keys, t.footnote_key)
group by 1, 2, 3 order by 1, 4 desc;
select cik, equity_like, count(*) as positions from pos group by 1, 2 order by 1, 2
