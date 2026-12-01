-- Household price by component, latest year, EUR per kWh; highest total first.
WITH p AS (
    SELECT c.country, CASE p.nrg_prc WHEN 'NRG_SUP' THEN 'Energy and supply' WHEN 'NETC' THEN 'Network costs'
                                     WHEN 'TAX_FEE_LEV_CHRG' THEN 'Taxes, fees and levies' WHEN 'VAT' THEN 'VAT' END AS component,
           p.value
    FROM nrg_pc_204_c AS p JOIN countries AS c USING (geo)
    WHERE (c.member OR c.geo = 'EU27_2020') AND p.nrg_prc IN ('NRG_SUP', 'NETC', 'TAX_FEE_LEV_CHRG', 'VAT')
      AND p.year = (SELECT max(year) FROM nrg_pc_204_c WHERE geo = 'EU27_2020')
)
SELECT country,
       round(sum(value) FILTER (WHERE component = 'Energy and supply'), 4) AS "Energy and supply",
       round(sum(value) FILTER (WHERE component = 'Network costs'), 4) AS "Network costs",
       round(sum(value) FILTER (WHERE component = 'Taxes, fees and levies'), 4) AS "Taxes, fees and levies",
       round(sum(value) FILTER (WHERE component = 'VAT'), 4) AS "VAT"
FROM p GROUP BY country ORDER BY sum(value) DESC, country
