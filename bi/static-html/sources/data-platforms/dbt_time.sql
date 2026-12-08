-- Chart: median time, raw to curated (dbt, and the Iceberg publish where there is one), at sf1, by platform, fastest first.
SELECT platform, round(median(seconds), 1) AS seconds
FROM runs
WHERE scale = 1
GROUP BY platform
ORDER BY seconds;
