-- Energy intensity, latest year: member states and the EU, kgoe per 1,000 PPS of GDP.
SELECT country, round(value, 1) AS value FROM ei
WHERE (member OR country = 'EU-27') AND year = (SELECT max(year) FROM ei WHERE country = 'EU-27')
ORDER BY value DESC, country
