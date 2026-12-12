-- Reads three models: dagster-dbt attaches it, as an asset check, to the one meta names.
{{ config(meta={'dagster': {'ref': {'name': 'plat_mart_revenue_by_nation_month'}}}) }}
-- The marts add up: revenue by nation and month, and by customer, both total the order lines' revenue,
-- within the rounding of each group's total to cents (half a cent per group at most).
with lines as (select sum(revenue) as total from {{ ref('plat_int_order_lines') }}),
by_month as (select sum(sum_revenue) as total, count(*) as n from {{ ref('plat_mart_revenue_by_nation_month') }}),
by_customer as (select sum(sum_revenue) as total, count(*) as n from {{ ref('plat_mart_customer_value') }})
select 1 as failure
from lines, by_month, by_customer
where abs(lines.total - by_month.total) > 0.005 * by_month.n + 0.01
    or abs(lines.total - by_customer.total) > 0.005 * by_customer.n + 0.01
