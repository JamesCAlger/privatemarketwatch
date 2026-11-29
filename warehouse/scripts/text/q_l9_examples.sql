-- L9: five examples per cause (deterministic order by a hash of the key); the label and page values where the cause reads them.
select cause, field, cik, result, value_new, value_production, label_value, page_value, old_wrong_pattern from (
  select cause, field, cik, result, value_new, value_production, label_value, page_value, old_wrong_pattern,
    row_number() over (partition by cause order by hash(accession || context_id)) as rn
  from cmp_name where cause is not null) where rn <= 5 order by cause, rn;
