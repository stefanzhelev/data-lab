-- Monthly consumption and production, PJ (imports left out: the EU series includes intra-EU trade).
PIVOT (
    SELECT strftime(month, '%Y-%m') AS month, flow, round(pj, 1) AS pj FROM gas
    WHERE geo = 'EU27_2020' AND flow IN ('Inland consumption', 'Production')
) ON flow IN ('Inland consumption', 'Production') USING first(pj) ORDER BY month
