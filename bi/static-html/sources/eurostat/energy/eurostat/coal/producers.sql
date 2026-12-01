-- Coal production by member state, latest year, Mt; largest first.
SELECT country,
       round(sum(mt) FILTER (WHERE coal = 'Hard coal'), 1) AS "Hard coal",
       round(sum(mt) FILTER (WHERE coal = 'Brown coal'), 1) AS "Brown coal"
FROM coal
WHERE member AND flow = 'Production' AND mt > 0 AND year = (SELECT max(year) FROM coal WHERE geo = 'EU27_2020')
GROUP BY country ORDER BY sum(mt) DESC, country
