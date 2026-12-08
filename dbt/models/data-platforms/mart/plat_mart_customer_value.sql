-- One row per customer who ordered: orders, revenue and first and last order.
select
    customer_key,
    market_segment,
    nation,
    count(distinct order_key) as order_count,
    cast(round(sum(revenue), 2) as decimal(18, 2)) as sum_revenue,
    min(order_date) as first_order_date,
    max(order_date) as last_order_date
from {{ ref('plat_int_order_lines') }}
group by customer_key, market_segment, nation
