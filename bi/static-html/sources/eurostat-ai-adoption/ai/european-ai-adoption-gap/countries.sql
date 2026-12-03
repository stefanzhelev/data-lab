-- Section 1: the share of enterprises using AI per country, the first and the latest survey year,
-- latest highest first. EU members and the other European countries surveyed.
SELECT geo_name AS country,
       max(enterprises_ai_pct) FILTER (WHERE year = (SELECT ent_first_year FROM latest)) AS "2021",
       max(enterprises_ai_pct) FILTER (WHERE year = (SELECT ent_year FROM latest)) AS "2025"
FROM countries
GROUP BY geo_name
HAVING "2025" IS NOT NULL
ORDER BY "2025" DESC, country
