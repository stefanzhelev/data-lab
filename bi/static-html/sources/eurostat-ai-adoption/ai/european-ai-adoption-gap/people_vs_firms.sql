-- Section 3: per country in the latest individuals' survey year, the share of people (16-74) who used
-- generative AI tools, and for work, next to the share of enterprises using AI that year.
SELECT geo_name AS country,
       individuals_genai_pct AS "People using generative AI",
       individuals_genai_work_pct AS "… for work",
       enterprises_ai_pct AS "Enterprises using AI"
FROM countries
WHERE year = (SELECT ind_year FROM latest) AND individuals_genai_pct IS NOT NULL
ORDER BY individuals_genai_pct DESC, country
