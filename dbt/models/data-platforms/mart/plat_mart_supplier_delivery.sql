-- How each supplier delivers: lines received after the committed date, and average days from ship to receipt.
select
    s.supplier_key as supplier_key,
    s.supplier as supplier,
    n.nation as supplier_nation,
    count(*) as line_count,
    sum(case when l.receipt_date > l.commit_date then 1 else 0 end) as late_line_count,
    cast(avg({{ plat_days('l.ship_date', 'l.receipt_date') }}) as double) as avg_transit_days
from {{ ref('plat_int_order_lines') }} as l
inner join {{ ref('plat_stg_supplier') }} as s on s.supplier_key = l.supplier_key
inner join {{ ref('plat_stg_nation') }} as n on n.nation_key = s.nation_key
group by s.supplier_key, s.supplier, n.nation
