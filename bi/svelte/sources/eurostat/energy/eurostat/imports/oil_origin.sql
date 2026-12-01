-- split: country
-- Origins of each member state's oil imports, %: its seven largest origins over all years, the rest
-- as "Other" (the palette has eight colours). Long form (year, origin, share): the origins differ
-- between countries.
WITH o AS (
    SELECT c.country, o.year, coalesce(l.label, o.partner) AS origin, o.value
    FROM nrg_ind_idooil AS o JOIN countries AS c USING (geo)
    LEFT JOIN labels AS l ON l.dim = 'geo' AND l.code = o.partner
    WHERE c.member AND o.value IS NOT NULL
),
ranked AS (
    SELECT country, origin, row_number() OVER (PARTITION BY country ORDER BY sum(value) DESC) AS rank
    FROM o GROUP BY country, origin
)
SELECT o.country, o.year, CASE WHEN r.rank <= 7 THEN o.origin ELSE 'Other' END AS origin, round(sum(o.value), 1) AS share
FROM o JOIN ranked AS r USING (country, origin)
GROUP BY ALL HAVING sum(o.value) > 0
ORDER BY o.country, o.year, min(r.rank)
