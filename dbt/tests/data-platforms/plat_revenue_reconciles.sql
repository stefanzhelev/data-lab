-- The marts add up: revenue by nation and month, and by customer, both total the order lines' revenue.
with lines as (select sum(revenue) as revenue from {{ ref('plat_int_order_lines') }}),
by_month as (select sum(revenue) as revenue from {{ ref('plat_mart_revenue_by_nation_month') }}),
by_customer as (select sum(revenue) as revenue from {{ ref('plat_mart_customer_value') }})
select 1 as failure
from lines, by_month, by_customer
where abs(lines.revenue - by_month.revenue) > 1 or abs(lines.revenue - by_customer.revenue) > 1
