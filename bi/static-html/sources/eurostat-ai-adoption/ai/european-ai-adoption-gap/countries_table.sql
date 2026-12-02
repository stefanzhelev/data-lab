-- Section 7: every country (and the EU) in the latest survey years: enterprises using AI overall and
-- by size, the gap to the EU, the rank among EU members, and people using generative AI.
SELECT e.geo_name AS country,
       e.enterprises_eu_rank AS eu_rank,
       e.enterprises_ai_pct,
       e.small_ai_pct,
       e.large_ai_pct,
       e.size_gap_pp,
       e.enterprises_gap_to_eu_pp,
       i.individuals_genai_pct,
       i.individuals_genai_work_pct,
       i.individuals_gap_to_eu_pp
FROM adoption_gap AS e
LEFT JOIN adoption_gap AS i ON i.geo = e.geo AND i.year = (SELECT ind_year FROM latest)
WHERE e.year = (SELECT ent_year FROM latest) AND e.geo_type IN ('eu', 'eu_member', 'other_country')
ORDER BY e.geo_type = 'eu' DESC, e.enterprises_ai_pct DESC NULLS LAST, country
