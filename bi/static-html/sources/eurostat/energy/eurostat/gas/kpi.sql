WITH c AS (SELECT month, pj FROM gas WHERE geo = 'EU27_2020' AND flow = 'Inland consumption'),
     last AS (SELECT max(month) AS m FROM c)
SELECT strftime((SELECT m FROM last), '%b %Y') AS latest,
       round(sum(pj) FILTER (WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH)) AS last_12m,
       round(sum(pj) FILTER (WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH) /
             sum(pj) FILTER (WHERE month BETWEEN DATE '2019-01-01' AND DATE '2021-12-01') * 3 - 1, 4) AS vs_2019_21
FROM c
