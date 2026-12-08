-- Chart: median dbt time, raw to curated, at sf1, by platform (fastest first) and where it ran.
PIVOT (
    SELECT platform, compute, round(median(dbt_seconds), 1) AS seconds
    FROM runs
    WHERE scale = 1
    GROUP BY ALL
)
ON compute IN ('GitHub Actions', 'Hugging Face Jobs')
USING first(seconds)
ORDER BY "GitHub Actions";
