-- Table: each read query's seconds, per platform that keeps its tables, at sf1 and sf10 (medians).
SELECT r.platform, r.scale, q.key AS query, round(median((q.value)::DOUBLE), 2) AS seconds
FROM runs AS r, json_each(r.read_by_query) AS q
WHERE r.read_by_query IS NOT NULL
GROUP BY ALL
ORDER BY r.scale, query, seconds;
