-- Imports from outside the EU, PJ: the six largest origins since 2015, the rest grouped.
WITH ext AS (
    SELECT t.year, t.partner, t.value / 1000 AS pj FROM nrg_ti_gas AS t
    WHERE length(t.partner) = 2 AND t.partner NOT IN (SELECT geo FROM countries)
),
top AS (SELECT partner FROM ext WHERE year >= 2015 GROUP BY partner ORDER BY sum(pj) DESC, partner LIMIT 6),
g AS (
    SELECT e.year, CASE WHEN e.partner IN (SELECT partner FROM top) THEN coalesce(l.label, e.partner) ELSE 'Other and unspecified' END AS origin,
           round(sum(e.pj)) AS pj
    FROM ext AS e LEFT JOIN labels AS l ON l.dim = 'geo' AND l.code = e.partner
    WHERE e.year >= 2010 GROUP BY ALL
)
PIVOT g ON origin USING first(pj) ORDER BY year
