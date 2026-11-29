-- L9 fix round: the rows whose warehouse value is read and production has none (result empty_in_production), with the source of the value.
select cik, report_date, accession, context_id, field, value_new, source_read, new_status from cmp_name where result = 'empty_in_production' order by 1, 3, 4;
