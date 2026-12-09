-- Table: each read query's seconds (median), per platform that keeps its tables, per scale: TPC-H's Q1, Q3, Q5
-- and Q6 on the kept staging tables, each on its first run (connection.sql's reads: the runs' own, or
-- data-platforms/reads.py's where the run's were throttled).
SELECT platform, scale, query, round(median(seconds), 2) AS seconds, max(threads) AS threads
FROM reads
GROUP BY ALL
ORDER BY scale, query, seconds;
