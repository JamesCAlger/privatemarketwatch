-- L9: sample of not_yet_explained rows.
select * from (
  select cik, field, result, value_new, value_production, label_value, page_value, source_read, new_status, label_outcome, rate_text, maturity_text, label_row_number, label_marker, label_affiliation, withheld_value,
    row_number() over (partition by cik, field, result order by hash(accession || context_id)) as rn
  from cmp_name where cause = 'not_yet_explained') where rn <= 7 order by cik, field, result, rn;
