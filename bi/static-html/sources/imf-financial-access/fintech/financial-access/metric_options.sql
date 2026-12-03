-- Section 3: the dropdown's metrics in the order of the sections (access, use, digital), with how many
-- countries have a recent value of each.
SELECT label || ' ' || unit AS metric, count(*) AS countries
FROM latest
WHERE section <> 'gender'
GROUP BY section, metric, label, unit
ORDER BY CASE section WHEN 'access' THEN 1 WHEN 'use' THEN 2 ELSE 3 END, min(metric)
