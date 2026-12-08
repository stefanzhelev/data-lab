-- TPC-H's pricing summary (its query 1, over every line rather than up to a ship date): quantities and
-- prices by return flag and line status. A total is never named after the column it sums (sum_*, not
-- `sum(revenue) as revenue`): the same name for different values invites bugs, and in ClickHouse the
-- alias even shadows the column for the rest of the query. Every total in the marts is rounded before
-- its cast, because ClickHouse's cast to decimal truncates where DuckDB's rounds.
select
    return_flag,
    line_status,
    cast(round(sum(quantity), 2) as decimal(18, 2)) as sum_quantity,
    cast(round(sum(extended_price), 2) as decimal(18, 2)) as sum_extended_price,
    cast(round(sum(revenue), 2) as decimal(18, 2)) as sum_revenue,
    cast(round(sum(revenue * (1 + tax)), 2) as decimal(18, 2)) as sum_charge,
    cast(avg(quantity) as double) as avg_quantity,
    cast(avg(extended_price) as double) as avg_price,
    cast(avg(discount) as double) as avg_discount,
    count(*) as line_count
from {{ ref('plat_int_order_lines') }}
group by return_flag, line_status
