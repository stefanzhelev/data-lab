-- TPC-H's pricing summary (its query 1, over every line rather than up to a ship date): quantities and
-- prices by return flag and line status. The totals are named sum_*, not after their column: in
-- ClickHouse an alias shadows the column it is named after, so `sum(revenue) as revenue` would turn
-- the charge's sum(revenue * ...) into an aggregate of an aggregate.
select
    return_flag,
    line_status,
    cast(sum(quantity) as decimal(18, 2)) as sum_quantity,
    cast(sum(extended_price) as decimal(18, 2)) as sum_extended_price,
    cast(sum(revenue) as decimal(18, 2)) as sum_revenue,
    cast(sum(revenue * (1 + tax)) as decimal(18, 2)) as sum_charge,
    cast(avg(quantity) as double) as avg_quantity,
    cast(avg(extended_price) as double) as avg_price,
    cast(avg(discount) as double) as avg_discount,
    count(*) as lines
from {{ ref('plat_int_order_lines') }}
group by return_flag, line_status
