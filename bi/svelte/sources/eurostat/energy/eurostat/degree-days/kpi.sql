WITH eu AS (SELECT * FROM dd WHERE geo = 'EU27_2020')
SELECT max(year) AS last_year,
       round(avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year > (SELECT max(year) FROM eu) - 10)) AS hdd_recent,
       round(avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year > (SELECT max(year) FROM eu) - 10)
         / avg(value) FILTER (WHERE indic_nrg = 'HDD' AND year BETWEEN 1980 AND 1989) - 1, 4) AS hdd_change,
       round(avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year > (SELECT max(year) FROM eu) - 10)) AS cdd_recent,
       round(avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year > (SELECT max(year) FROM eu) - 10)
         / avg(value) FILTER (WHERE indic_nrg = 'CDD' AND year BETWEEN 1980 AND 1989) - 1, 4) AS cdd_change
FROM eu
