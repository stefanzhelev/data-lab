-- Table: does every platform give the same answer? Each mart read back from the curated bucket (the latest
-- run per platform and scale) and joined to DuckDB's on its key, row by row. A row matches when its keys,
-- counts and decimal sums are equal and its averages within 0.000001: Snowflake keeps an average to 6
-- decimal places (15.122625215… is 15.122625 there), and engines add floating point numbers in different
-- orders. A mart matches when every row does, on both sides; a platform, when all four marts do.
WITH src AS (
    SELECT regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']) AS k, *
    FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/pricing_summary.parquet', filename = true, union_by_name = true)
),
pricing AS (
    SELECT k.p AS platform_key, k.s::DOUBLE AS scale, return_flag, line_status,
        sum_quantity::DECIMAL(18, 2) AS q, sum_extended_price::DECIMAL(18, 2) AS ep, sum_revenue::DECIMAL(18, 2) AS rv,
        sum_charge::DECIMAL(18, 2) AS ch, avg_quantity AS aq, avg_price AS ap, avg_discount AS ad, line_count::BIGINT AS n
    FROM src
),
nation AS (
    SELECT k.p AS platform_key, k.s::DOUBLE AS scale, region, nation, month,
        sum_revenue::DECIMAL(18, 2) AS rv, order_count::BIGINT AS o, line_count::BIGINT AS n
    FROM (SELECT regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']) AS k, *
        FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/revenue_by_nation_month.parquet', filename = true, union_by_name = true))
),
customer AS (
    SELECT k.p AS platform_key, k.s::DOUBLE AS scale, customer_key::BIGINT AS ck, market_segment, nation,
        order_count::BIGINT AS o, sum_revenue::DECIMAL(18, 2) AS rv, first_order_date AS fd, last_order_date AS ld
    FROM (SELECT regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']) AS k, *
        FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/customer_value.parquet', filename = true, union_by_name = true))
),
supplier AS (
    SELECT k.p AS platform_key, k.s::DOUBLE AS scale, supplier_key::BIGINT AS sk, supplier, supplier_nation,
        line_count::BIGINT AS n, late_line_count::BIGINT AS late, avg_transit_days AS td
    FROM (SELECT regexp_extract(filename, 'data-platforms/([^/]+)/tpch/sf([0-9.]+)/', ['p', 's']) AS k, *
        FROM read_parquet('s3://data-lab-curated/data-platforms/*/tpch/sf*/mart/supplier_delivery.parquet', filename = true, union_by_name = true))
),
-- One row per mart, platform and scale: its rows, and the rows that differ from DuckDB's or exist on one side only.
checks AS (
    SELECT 'pricing_summary' AS mart, coalesce(m.platform_key, o.platform_key) AS platform_key, coalesce(m.scale, d.scale) AS scale,
        count(m.platform_key) AS row_count,
        count(*) FILTER (m.platform_key IS NULL OR d.platform_key IS NULL OR m.q <> d.q OR m.ep <> d.ep OR m.rv <> d.rv
            OR m.ch <> d.ch OR m.n <> d.n OR abs(m.aq - d.aq) > 1e-6 OR abs(m.ap - d.ap) > 1e-6 OR abs(m.ad - d.ad) > 1e-6) AS rows_differing
    FROM (SELECT DISTINCT platform_key, scale FROM pricing) AS o
    JOIN pricing AS d ON d.platform_key = 'duckdb' AND d.scale = o.scale
    FULL JOIN pricing AS m ON m.platform_key = o.platform_key AND m.scale = d.scale
        AND m.return_flag = d.return_flag AND m.line_status = d.line_status
    GROUP BY ALL
    UNION ALL
    SELECT 'revenue_by_nation_month', coalesce(m.platform_key, o.platform_key), coalesce(m.scale, d.scale),
        count(m.platform_key),
        count(*) FILTER (m.platform_key IS NULL OR d.platform_key IS NULL OR m.rv <> d.rv OR m.o <> d.o OR m.n <> d.n)
    FROM (SELECT DISTINCT platform_key, scale FROM nation) AS o
    JOIN nation AS d ON d.platform_key = 'duckdb' AND d.scale = o.scale
    FULL JOIN nation AS m ON m.platform_key = o.platform_key AND m.scale = d.scale
        AND m.region = d.region AND m.nation = d.nation AND m.month = d.month
    GROUP BY ALL
    UNION ALL
    SELECT 'customer_value', coalesce(m.platform_key, o.platform_key), coalesce(m.scale, d.scale),
        count(m.platform_key),
        count(*) FILTER (m.platform_key IS NULL OR d.platform_key IS NULL OR m.market_segment <> d.market_segment
            OR m.nation <> d.nation OR m.o <> d.o OR m.rv <> d.rv OR m.fd <> d.fd OR m.ld <> d.ld)
    FROM (SELECT DISTINCT platform_key, scale FROM customer) AS o
    JOIN customer AS d ON d.platform_key = 'duckdb' AND d.scale = o.scale
    FULL JOIN customer AS m ON m.platform_key = o.platform_key AND m.scale = d.scale AND m.ck = d.ck
    GROUP BY ALL
    UNION ALL
    SELECT 'supplier_delivery', coalesce(m.platform_key, o.platform_key), coalesce(m.scale, d.scale),
        count(m.platform_key),
        count(*) FILTER (m.platform_key IS NULL OR d.platform_key IS NULL OR m.supplier <> d.supplier
            OR m.supplier_nation <> d.supplier_nation OR m.n <> d.n OR m.late <> d.late OR abs(m.td - d.td) > 1e-6)
    FROM (SELECT DISTINCT platform_key, scale FROM supplier) AS o
    JOIN supplier AS d ON d.platform_key = 'duckdb' AND d.scale = o.scale
    FULL JOIN supplier AS m ON m.platform_key = o.platform_key AND m.scale = d.scale AND m.sk = d.sk
    GROUP BY ALL
)
SELECT
    CASE platform_key
        WHEN 'duckdb' THEN 'DuckDB In Memory' WHEN 'ducklake' THEN 'DuckLake' WHEN 'clickhouse' THEN 'ClickHouse In Memory'
        WHEN 'snowflake' THEN 'Snowflake' WHEN 'ducklake_iceberg' THEN 'DuckLake + Iceberg'
        WHEN 'ducklake_local' THEN 'DuckLake, local catalog'
        WHEN 'duckdb_lake' THEN 'DuckDB'
    END AS platform,
    scale,
    count(*) AS marts,
    count(*) FILTER (rows_differing = 0) AS marts_matching,
    sum(row_count) AS mart_rows,
    sum(rows_differing) AS rows_differing
FROM checks
WHERE scale >= 1 AND platform_key <> 'duckdb'
GROUP BY ALL
ORDER BY scale, platform;
