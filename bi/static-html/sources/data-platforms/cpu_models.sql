-- Table: the CPU models each place ran on, and how many runs got each.
SELECT compute, cpu_model, count(*) AS runs
FROM runs
GROUP BY ALL
ORDER BY compute, runs DESC, cpu_model;
