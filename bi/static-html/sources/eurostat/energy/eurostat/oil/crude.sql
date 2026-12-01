-- Crude imports of the reporting member states: volume-weighted price and volume, by month.
WITH m AS (
    SELECT o.month, o.geo,
           max(o.value) FILTER (WHERE o.indic_nrg = 'VOL_THS_BBL') AS volume,
           max(o.value) FILTER (WHERE o.indic_nrg = 'AVGPRC_USD_BBL') AS price
    FROM nrg_cb_cosm AS o JOIN countries AS c USING (geo)
    WHERE c.member GROUP BY ALL
)
SELECT strftime(month, '%Y-%m') AS month,
       round(sum(price * volume) FILTER (WHERE price > 0) / sum(volume) FILTER (WHERE price > 0), 2) AS usd_per_bbl,
       round(sum(volume) / 1000, 1) AS million_bbl
FROM m WHERE volume > 0
GROUP BY month ORDER BY month
