WITH eu AS (SELECT * FROM elc WHERE geo = 'EU27_2020'),
     last AS (SELECT max(month) AS m FROM eu WHERE fuel = 'Total'),
     y AS (SELECT fuel, sum(twh) AS twh FROM eu WHERE month > (SELECT m FROM last) - INTERVAL 12 MONTH GROUP BY fuel)
SELECT strftime((SELECT m FROM last), '%b %Y') AS latest,
       round((SELECT twh FROM y WHERE fuel = 'Total')) AS total,
       round((SELECT sum(twh) FROM y WHERE fuel IN ('Hydro', 'Wind', 'Solar', 'Bioenergy')) / (SELECT twh FROM y WHERE fuel = 'Total'), 4) AS renewable_share,
       round((SELECT twh FROM y WHERE fuel = 'Wind') / (SELECT twh FROM y WHERE fuel = 'Total'), 4) AS wind_share,
       round((SELECT twh FROM y WHERE fuel = 'Solar') / (SELECT twh FROM y WHERE fuel = 'Total'), 4) AS solar_share
