-- Section 6: the 300 tasks with the largest share of Claude.ai conversations in the latest period,
-- with their share (%) in every period: one column per period (the page orders them by periods.json).
WITH top AS (
    SELECT task_key, task_pct AS latest_pct FROM onet_tasks
    WHERE source_id = 'claude_ai' AND date_start = (SELECT max(date_start) FROM onet_tasks)
    ORDER BY task_pct DESC, task_key LIMIT 300
),
t AS (
    SELECT o.task_key, top.latest_pct, o.task_name, p.period, round(o.task_pct, 2) AS task_pct
    FROM onet_tasks AS o JOIN top USING (task_key) JOIN periods AS p USING (date_start)
    WHERE o.source_id = 'claude_ai'
)
SELECT * EXCLUDE (task_key, latest_pct) FROM (
    PIVOT t ON period USING first(task_pct) GROUP BY task_key, latest_pct, task_name
)
ORDER BY latest_pct DESC, task_name, task_key  -- task_key: a fixed order for tied shares
