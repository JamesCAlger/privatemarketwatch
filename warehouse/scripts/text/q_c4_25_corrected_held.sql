-- C4: held values of the 60 positions read after corrections (int_class_corrected_page.held)
select cik, field, held_summary, count(*) n from int_class_corrected_page where held_summary is not null group by all
