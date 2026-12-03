-- Section 4: the share of enterprises using AI in the EU by economic activity (NACE Rev. 2 sections
-- and the ICT sector), the first and the latest survey year, latest highest first.
WITH s AS (
    SELECT * FROM sectors
    WHERE geo = 'EU27_2020' AND nace_r2 IN ('C', 'D', 'E', 'F', 'G', 'H', 'I', 'J', 'L', 'M', 'N', 'ICT')
)
SELECT CASE nace_r2
           WHEN 'ICT' THEN 'ICT sector'
           WHEN 'C' THEN 'Manufacturing'
           WHEN 'D' THEN 'Energy supply'
           WHEN 'E' THEN 'Water and waste'
           WHEN 'F' THEN 'Construction'
           WHEN 'G' THEN 'Wholesale and retail trade'
           WHEN 'H' THEN 'Transport and storage'
           WHEN 'I' THEN 'Accommodation and food'
           WHEN 'J' THEN 'Information and communication'
           WHEN 'L' THEN 'Real estate'
           WHEN 'M' THEN 'Professional, scientific and technical'
           WHEN 'N' THEN 'Administrative and support services'
       END AS sector,
       max(ai_pct) FILTER (WHERE year = (SELECT ent_first_year FROM latest)) AS "2021",
       max(ai_pct) FILTER (WHERE year = (SELECT ent_year FROM latest)) AS "2025"
FROM s
GROUP BY nace_r2
ORDER BY "2025" DESC
