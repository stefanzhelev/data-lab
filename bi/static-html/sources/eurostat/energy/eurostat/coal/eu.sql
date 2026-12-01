PIVOT (SELECT year, coal || ' · ' || flow AS series, round(mt, 1) AS mt FROM coal WHERE geo = 'EU27_2020' AND flow IS NOT NULL)
ON series IN ('Hard coal · Production', 'Hard coal · Imports', 'Hard coal · Inland consumption',
              'Brown coal · Production', 'Brown coal · Imports', 'Brown coal · Inland consumption')
USING first(mt) ORDER BY year
