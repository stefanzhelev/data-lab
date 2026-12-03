-- The headline numbers, one row: the EU's shares, the leading and trailing member states, and the
-- size gap, in the latest survey years.
WITH ent AS (
    SELECT * FROM countries WHERE year = (SELECT ent_year FROM latest) AND geo_type = 'eu_member'
          AND enterprises_ai_pct IS NOT NULL
)
SELECT
    (SELECT ent_year FROM latest) AS ent_year,
    (SELECT ent_first_year FROM latest) AS ent_first_year,
    (SELECT ind_year FROM latest) AS ind_year,
    (SELECT enterprises_ai_pct FROM eu WHERE year = (SELECT ent_year FROM latest)) AS eu_ent_pct,
    (SELECT enterprises_ai_pct FROM eu WHERE year = (SELECT ent_first_year FROM latest)) AS eu_ent_first_pct,
    (SELECT small_ai_pct FROM eu WHERE year = (SELECT ent_year FROM latest)) AS eu_small_pct,
    (SELECT large_ai_pct FROM eu WHERE year = (SELECT ent_year FROM latest)) AS eu_large_pct,
    (SELECT individuals_genai_pct FROM eu WHERE year = (SELECT ind_year FROM latest)) AS eu_ind_pct,
    (SELECT individuals_genai_work_pct FROM eu WHERE year = (SELECT ind_year FROM latest)) AS eu_ind_work_pct,
    (SELECT arg_max(geo_name, enterprises_ai_pct) FROM ent) AS leader,
    (SELECT max(enterprises_ai_pct) FROM ent) AS leader_pct,
    (SELECT arg_min(geo_name, enterprises_ai_pct) FROM ent) AS laggard,
    (SELECT min(enterprises_ai_pct) FROM ent) AS laggard_pct,
    (SELECT count(*) FROM ent WHERE enterprises_gap_to_eu_pp < 0) AS members_below_eu
