-- One row per customer who ordered: orders, revenue and first and last order.
select
    customer_key,
    market_segment,
    nation,
    count(distinct order_key) as orders,
    cast(round(sum(revenue), 2) as decimal(18, 2)) as revenue,
    min(order_date) as first_order,
    max(order_date) as last_order
from {{ ref('plat_int_order_lines') }}
group by customer_key, market_segment, nation
