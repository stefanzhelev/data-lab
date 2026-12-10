-- Every order line with its order, customer, nation and region: the widest table of the pipeline, and
-- the one each mart reads. Revenue is the line's price after discount, before tax.
select
    l.order_key as order_key,
    l.line_number as line_number,
    l.supplier_key as supplier_key,
    o.customer_key as customer_key,
    o.order_date as order_date,
    o.order_priority as order_priority,
    c.market_segment as market_segment,
    n.nation as nation,
    r.region as region,
    l.quantity as quantity,
    l.extended_price as extended_price,
    l.discount as discount,
    l.tax as tax,
    l.extended_price * (1 - l.discount) as revenue,
    l.return_flag as return_flag,
    l.line_status as line_status,
    l.ship_date as ship_date,
    l.commit_date as commit_date,
    l.receipt_date as receipt_date,
    l.ship_mode as ship_mode
    {{- plat_partition_column('order_month', 'o.order_date') }}
from {{ ref('plat_stg_lineitem') }} as l
inner join {{ ref('plat_stg_orders') }} as o on o.order_key = l.order_key
inner join {{ ref('plat_stg_customer') }} as c on c.customer_key = o.customer_key
inner join {{ ref('plat_stg_nation') }} as n on n.nation_key = c.nation_key
inner join {{ ref('plat_stg_region') }} as r on r.region_key = n.region_key
{{ plat_period_filter('o.order_date') }}
