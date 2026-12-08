-- TPC-H's pricing summary (its query 1, over every line rather than up to a ship date): quantities and
-- prices by return flag and line status.
select
    return_flag,
    line_status,
    cast(sum(quantity) as decimal(18, 2)) as quantity,
    cast(sum(extended_price) as decimal(18, 2)) as extended_price,
    cast(sum(revenue) as decimal(18, 2)) as revenue,
    cast(sum(revenue * (1 + tax)) as decimal(18, 2)) as charge,
    cast(avg(quantity) as double) as avg_quantity,
    cast(avg(extended_price) as double) as avg_price,
    cast(avg(discount) as double) as avg_discount,
    count(*) as lines
from {{ ref('plat_int_order_lines') }}
group by return_flag, line_status
