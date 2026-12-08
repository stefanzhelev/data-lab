-- Revenue and orders by the customer's region and nation and the order's month.
select
    region,
    nation,
    {{ plat_month('order_date') }} as month,
    cast(round(sum(revenue), 2) as decimal(18, 2)) as revenue,
    count(distinct order_key) as orders,
    count(*) as lines
from {{ ref('plat_int_order_lines') }}
group by region, nation, {{ plat_month('order_date') }}
