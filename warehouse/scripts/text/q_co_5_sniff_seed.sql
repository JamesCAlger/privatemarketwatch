-- Owner rulings of 2026-11-30: why DuckDB's sniffer refused the edited seed class_category.csv (diagnostic only).
select * from read_csv('seeds/class_category.csv', types = {'value': 'varchar', 'definition': 'varchar', 'printed_example': 'varchar',
    'sort_order': 'integer', 'takes_lien': 'boolean', 'parent': 'varchar', 'family': 'varchar', 'fund_vehicle_category': 'varchar'})
