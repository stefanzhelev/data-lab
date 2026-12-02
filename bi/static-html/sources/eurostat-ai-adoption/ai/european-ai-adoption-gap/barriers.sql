-- Section 6: why EU enterprises that considered AI don't use it: the share of them citing each
-- reason, the first year asked (2023) and the latest, latest most cited first.
SELECT barrier_name(indic_is) AS reason,
       max(pct_of_considered) FILTER (WHERE year = 2023) AS "2023",
       max(pct_of_considered) FILTER (WHERE year = (SELECT ent_year FROM latest)) AS "2025"
FROM barriers
WHERE geo = 'EU27_2020'
GROUP BY indic_is
ORDER BY "2025" DESC
