-- Text slice L task L6: the name worklist by kind, fund and key (units, positions, distinct texts, proposable). Read-only. Quoted in baseline section 6.
select unit_kind, cik[7:10] as fund_end, key_a, family, rows_in_unit, distinct_texts, proposable, proposal_kind, first_report_date, last_report_date, unit_key
from int_text_name_worklist order by unit_kind, cik, key_a, family;
