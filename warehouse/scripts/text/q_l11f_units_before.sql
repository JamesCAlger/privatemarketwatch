select unit_key, right(cik,4) c, unit_kind || ':' || key_a || ':' || key_b as k from read_parquet('../scratch/2026-11-29_l11f/int_text_name_worklist_before.parquet') order by 2
