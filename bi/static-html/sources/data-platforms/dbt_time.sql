-- Chart: median dbt time, raw to curated, at sf1, by platform, fastest first.
SELECT platform, round(median(dbt_seconds), 1) AS seconds
FROM runs
WHERE scale = 1
GROUP BY platform
ORDER BY seconds;
