-- Text slice L task L8: how name corrections land in int_name_corrected, never erasing. Ceiling 0 problems.
--   (1) every applied name correction (step text) names a row of int_name_corrected with status corrected, or withdrawn for a
--       withdrawal, whose value is the correction's text (value_after; null for a withdrawal) and whose value_before is the value
--       the correction saw;
--   (2) a name correction is a no-op only if the value the correction requests is already the baseline. Where no applied
--       correction sets that name, the final value also equals that baseline, including after page placement;
--   (3) every row has the read's value beside the value (value_read) as the read gives it: a row with status read has value = value_read;
--   (4) differs_from_page is set exactly on an applied row, true where the page has a value that differs from the corrected one.
--   (5) final fix wave: status no_page_row as defined (int_name_corrected header); a row with status no_page_row counts as read in (2) to (4).
--   (6) L11 part B: status page_row_after_corrections exactly on a position placed after corrections (page_row_found_by after_corrections)
--       with no applied correction; it counts as read in (2) and (4), and its value is the page value where there is one (graded
--       untested), else nothing for a withheld instrument, else the read's value; its reason is one of five.
with applied as (
    select a.correction_id, a.accession, a.context_id, a.field_row as field, a.is_withdrawal, a.value_before, a.value_after, a.reason
    from {{ ref('int_correction_application') }} a
    where a.step = 'text' and a.outcome = 'applied'
)

select 'applied name correction not shown in int_name_corrected' as problem, a.correction_id, a.accession, a.context_id, a.field
from applied a
left join {{ ref('int_name_corrected') }} n on n.accession = a.accession and n.context_id = a.context_id and n.field = a.field
where n.field is null
   or n.status not in ('corrected', 'withdrawn')
   or n.status is distinct from case when a.is_withdrawal then 'withdrawn' else 'corrected' end
   or n.value is distinct from a.value_after
   or n.value_before is distinct from a.value_before
   -- fix round 1: the row carries the reason class of the applied outcome (it changes no value)
   or n.reason is distinct from case when a.is_withdrawal then 'correction_withdrawn'
                                     when a.reason is null then 'correction_applied'
                                     else 'correction_applied_' || a.reason end
union all
select 'no-op name correction differs from the baseline', r.correction_id, r.accession, r.context_id, r.field_row
from {{ ref('int_correction_application') }} r
left join {{ ref('int_name_corrected') }} n on n.accession = r.accession and n.context_id = r.context_id and n.field = r.field_row
where r.step = 'text' and r.outcome = 'no_op' and r.reason in ('reproduced_by_read', 'already_absent')
  and not exists (
      select 1 from applied a where a.accession = r.accession and a.context_id = r.context_id and a.field = r.field_row)
  and ((n.field is null and r.reason = 'reproduced_by_read')
       or n.status not in ('read', 'no_page_row', 'page_row_after_corrections')
       or n.value is distinct from r.value_after
       or n.value_before is distinct from r.value_before)
union all
select 'status read but value is not the read value', null, accession, context_id, field
from {{ ref('int_name_corrected') }}
where status in ('read', 'no_page_row') and value is distinct from value_read
union all
select 'differs_from_page not set as defined', correction_id, accession, context_id, field
from {{ ref('int_name_corrected') }}
where (status in ('read', 'no_page_row', 'page_row_after_corrections') and differs_from_page is not null)
   or (status not in ('read', 'no_page_row', 'page_row_after_corrections') and differs_from_page is null)
   or (status not in ('read', 'no_page_row', 'page_row_after_corrections') and differs_from_page is distinct from (page_value is not null and page_value is distinct from value))
union all
-- final fix wave (controller ruling 34): status no_page_row exactly on a published position with no printed row and no applied correction;
-- its value is a label value graded untested, or empty; its reason is one of three; a page value never appears on such a row
select 'no_page_row status or reason not as defined', correction_id, accession, context_id, field
from {{ ref('int_name_corrected') }}
where (status = 'no_page_row') is distinct from (coalesce(is_published, false) and not has_page_row and correction_id is null)
   or (status = 'no_page_row' and (reason is null or reason not in ('no_page_row_label_read', 'no_page_row_whole_label', 'no_page_row_no_value')))
   or (status = 'no_page_row' and value is not null and (source_read is distinct from 'label' or grade_read is distinct from 'untested'))
   or (not has_page_row and source_read = 'page')
union all
-- L11 part B: status page_row_after_corrections as defined
select 'page_row_after_corrections status, value or reason not as defined', correction_id, accession, context_id, field
from {{ ref('int_name_corrected') }}
where (status = 'page_row_after_corrections') is distinct from (coalesce(page_row_found_by = 'after_corrections', false) and correction_id is null)
   or (status = 'page_row_after_corrections' and not has_page_row)
   or (status = 'page_row_after_corrections' and page_value is not null and (value is distinct from page_value or value_grade is distinct from 'untested'
       or reason is distinct from 'after_corrections_page'))
   or (status = 'page_row_after_corrections' and page_value is null and reason = 'after_corrections_withheld' and value is not null)
   -- L11 fix round 1 (review M9): the page reason needs a page value
   or (status = 'page_row_after_corrections' and reason = 'after_corrections_page' and page_value is null)
   or (status = 'page_row_after_corrections' and page_value is null and reason <> 'after_corrections_withheld' and value is distinct from value_read)
   or (status = 'page_row_after_corrections' and (reason is null or reason not in ('after_corrections_page', 'after_corrections_label_read',
       'after_corrections_whole_label', 'after_corrections_withheld', 'after_corrections_no_value')))
