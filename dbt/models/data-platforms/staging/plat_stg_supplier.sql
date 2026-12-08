-- depends_on: {{ source('plat_raw', 'supplier') }}
select
    s_suppkey as supplier_key,
    s_name as supplier,
    s_nationkey as nation_key,
    s_acctbal as account_balance
from {{ plat_raw('supplier') }}
