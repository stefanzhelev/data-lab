-- split: source
-- Section 6: the 15 O*NET tasks with the largest share of conversations in the latest period, %.
-- Statements over 70 characters are cut for the axis (the table below has them whole).
SELECT source_name(source_id) AS source,
       CASE WHEN length(task_name) > 70 THEN rtrim(left(task_name, 68)) || '…' ELSE task_name END AS task,
       round(task_pct, 2) AS task_pct
FROM onet_tasks
WHERE date_start = (SELECT max(date_start) FROM onet_tasks) AND task_rank <= 15
ORDER BY source, task_rank, task  -- task: a fixed order for tied shares
