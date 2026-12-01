WITH eu AS (SELECT * FROM h2 WHERE geo = 'EU27_2020' AND year = (SELECT max(year) FROM h2 WHERE geo = 'EU27_2020'))
SELECT max(year) AS year, round(sum(pj)) AS total,
       round(sum(pj) FILTER (WHERE route = 'Natural gas') / sum(pj), 4) AS gas_share,
       round(sum(pj) FILTER (WHERE route = 'Electrolysis') / sum(pj), 4) AS electrolysis_share
FROM eu
