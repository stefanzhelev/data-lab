-- Revenue and orders by the customer's region and nation and the order's month.
select
    region,
    nation,
    {{ plat_month('order_date') }} as month,
    cast(round(sum(revenue), 2) as decimal(18, 2)) as sum_revenue,
    count(distinct order_key) as order_count,
    count(*) as line_count
from {{ ref('plat_int_order_lines') }}
group by region, nation, {{ plat_month('order_date') }}
