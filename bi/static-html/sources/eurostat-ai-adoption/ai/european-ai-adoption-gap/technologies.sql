-- Section 5: the share of EU enterprises using each kind of AI technology, per survey year
-- (image, video and audio generation asked from 2025). Columns largest in the latest year first.
WITH t AS (
    SELECT year::varchar AS year, technology_name(indic_is) AS technology, ai_pct
    FROM technologies WHERE geo = 'EU27_2020'
)
PIVOT t ON technology IN (
    'Text mining', 'Image, video, audio generation', 'Language generation', 'Speech recognition',
    'Process automation', 'Machine learning', 'Image recognition', 'Autonomous machines'
) USING first(ai_pct) GROUP BY year ORDER BY year
