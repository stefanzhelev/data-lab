-- Runs after the five marts are loaded (tables/), before the page's queries (ai/european-ai-adoption-gap/).

-- The latest survey year of each survey: enterprises (2021, 2023-2025) and individuals (2025 on).
CREATE TABLE latest AS
SELECT max(year) FILTER (WHERE enterprises_ai_pct IS NOT NULL) AS ent_year,
       min(year) FILTER (WHERE enterprises_ai_pct IS NOT NULL) AS ent_first_year,
       max(year) FILTER (WHERE individuals_genai_pct IS NOT NULL) AS ind_year
FROM adoption_gap;

-- Countries only (EU members and the other European countries Eurostat surveys), not the EU or the euro area.
CREATE VIEW countries AS
SELECT * FROM adoption_gap WHERE geo_type IN ('eu_member', 'other_country');

CREATE VIEW eu AS
SELECT * FROM adoption_gap WHERE geo = 'EU27_2020';

-- Short names for the AI technologies, for chart legends (Eurostat's run to a full sentence).
CREATE MACRO technology_name(code) AS CASE code
    WHEN 'E_AI_TTM' THEN 'Text mining'
    WHEN 'E_AI_TSR' THEN 'Speech recognition'
    WHEN 'E_AI_TNLG' THEN 'Language generation'
    WHEN 'E_AI_TIR' THEN 'Image recognition'
    WHEN 'E_AI_TML' THEN 'Machine learning'
    WHEN 'E_AI_TPA' THEN 'Process automation'
    WHEN 'E_AI_TAR' THEN 'Autonomous machines'
    WHEN 'E_AI_TPVSG' THEN 'Image, video, audio generation'
END;

CREATE MACRO barrier_name(code) AS CASE code
    WHEN 'E_AI_BLE' THEN 'Lack of expertise'
    WHEN 'E_AI_BLEG' THEN 'Unclear legal consequences'
    WHEN 'E_AI_BCDP' THEN 'Data protection and privacy'
    WHEN 'E_AI_BDDT' THEN 'Data availability or quality'
    WHEN 'E_AI_BINC' THEN 'Incompatible with existing systems'
    WHEN 'E_AI_BCST' THEN 'Costs too high'
    WHEN 'E_AI_BEC' THEN 'Ethical considerations'
    WHEN 'E_AI_BNU' THEN 'Not useful for the business'
END;
