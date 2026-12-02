-- Section 3: the AI labs using the sites: H100 equivalents (millions) of the sites that list each lab,
-- on the snapshot date. A site with several users counts in full for each, so the bars overlap.
WITH u AS (
    SELECT trim(unnest(string_split(users, ','))) AS lab, current_h100e
    FROM data_centers WHERE users IS NOT NULL
)
SELECT lab, round(sum(current_h100e) / 1e6, 2) AS h100e_millions
FROM u
GROUP BY lab
HAVING sum(current_h100e) > 0
ORDER BY h100e_millions DESC
LIMIT 12
