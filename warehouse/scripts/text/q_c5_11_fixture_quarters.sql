-- C5: quarters per fund in the full build (the CI fixture is checked from its own database, see the baseline)
select cik, count(distinct report_date) q from int_text_class_read group by 1
