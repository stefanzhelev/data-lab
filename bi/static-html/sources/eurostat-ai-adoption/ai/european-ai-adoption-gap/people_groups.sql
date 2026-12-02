-- Section 3: the share of people in the EU who used generative AI tools, and for work, by group:
-- age, sex, education, occupation and where they live, in the order listed.
WITH groups(i, ind_type, name) AS (VALUES
    (1, 'Y16_24', 'Age 16-24'), (2, 'Y25_34', 'Age 25-34'), (3, 'Y35_44', 'Age 35-44'),
    (4, 'Y45_54', 'Age 45-54'), (5, 'Y55_64', 'Age 55-64'), (6, 'Y65_74', 'Age 65-74'),
    (7, 'M_Y16_74', 'Men'), (8, 'F_Y16_74', 'Women'),
    (9, 'I0_2', 'Low formal education'), (10, 'I3_4', 'Medium formal education'), (11, 'I5_8', 'High formal education'),
    (12, 'STUD', 'Students'), (13, 'ISCO_ICT', 'ICT professionals'), (14, 'ISCO0_5', 'Non-manual workers'),
    (15, 'ISCO6_9', 'Manual workers'), (16, 'UNE', 'Unemployed'), (17, 'RETIR_OTHER', 'Retired or inactive'),
    (18, 'IND_DEG1', 'Cities'), (19, 'IND_DEG2', 'Towns and suburbs'), (20, 'IND_DEG3', 'Rural areas')
)
SELECT g.name AS "group",
       i.genai_pct AS "Used generative AI",
       i.genai_work_pct AS "… for work"
FROM groups AS g
JOIN individuals AS i USING (ind_type)
WHERE i.geo = 'EU27_2020' AND i.year = (SELECT ind_year FROM latest)
ORDER BY g.i
