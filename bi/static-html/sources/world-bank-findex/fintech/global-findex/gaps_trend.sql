-- Section 3: in developing economies, the gap in account ownership between the two halves of each
-- split, in percentage points (the better-served group's share minus the other's), by round. Rural
-- and urban are in the latest round only, so not here.
SELECT wave::varchar AS round,
       max(gap_pp) FILTER (WHERE split = 'education') AS "Secondary vs primary education",
       max(gap_pp) FILTER (WHERE split = 'laborforce') AS "In vs out of the labour force",
       max(gap_pp) FILTER (WHERE split = 'income') AS "Richest 60% vs poorest 40%",
       max(gap_pp) FILTER (WHERE split = 'age_cat') AS "Ages 25+ vs 15-24",
       max(gap_pp) FILTER (WHERE split = 'gender') AS "Men vs women"
FROM gaps
WHERE economy = 'LMY' AND indicator = 'account_t_d'
GROUP BY wave
ORDER BY wave
