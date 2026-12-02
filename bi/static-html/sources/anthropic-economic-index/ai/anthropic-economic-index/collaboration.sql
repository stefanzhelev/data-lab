-- split: source
-- Section 2: the six collaboration patterns, % per period (stacked to 100): the two automation
-- patterns first, then the three augmentation ones, then "none".
SELECT source_name(g.source_id) AS source, p.period,
       round(max(value) FILTER (WHERE metric_id = 'collaboration_directive_pct'), 1)      AS "Directive",
       round(max(value) FILTER (WHERE metric_id = 'collaboration_feedback_loop_pct'), 1)  AS "Feedback loop",
       round(max(value) FILTER (WHERE metric_id = 'collaboration_task_iteration_pct'), 1) AS "Task iteration",
       round(max(value) FILTER (WHERE metric_id = 'collaboration_learning_pct'), 1)       AS "Learning",
       round(max(value) FILTER (WHERE metric_id = 'collaboration_validation_pct'), 1)     AS "Validation",
       round(max(value) FILTER (WHERE metric_id = 'collaboration_none_pct'), 1)           AS "None"
FROM global_trends AS g JOIN periods AS p USING (date_start)
WHERE g.metric_group = 'collaboration'
GROUP BY ALL
ORDER BY source, min(p.date_start)
