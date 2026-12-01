-- Solar and wind capacity by member state, latest year, GW; largest total first.
WITH t AS (
    SELECT country, CASE WHEN technology = 'Solar PV' THEN 'Solar PV' ELSE 'Wind' END AS technology, sum(gw) AS gw
    FROM rw_cap
    WHERE member AND technology IN ('Solar PV', 'Onshore wind', 'Offshore wind')
      AND year = (SELECT max(year) FROM rw_cap WHERE geo = 'EU27_2020')
    GROUP BY ALL
)
SELECT country, round(sum(gw) FILTER (WHERE technology = 'Solar PV'), 1) AS "Solar PV",
       round(sum(gw) FILTER (WHERE technology = 'Wind'), 1) AS "Wind"
FROM t GROUP BY country ORDER BY sum(gw) DESC, country
