-- Runs after the two marts are loaded (tables/), before the page's queries (fintech/cashless-payments/).

-- The latest year most countries report (the last with cashless payments per inhabitant), and the first.
CREATE TABLE years AS
SELECT max(year) FILTER (WHERE cashless_per_inhabitant IS NOT NULL) AS last_year, min(year) AS first_year
FROM countries;

-- The countries' measures long, one row per economy, year and measure with a value, for the headline
-- numbers: val('IN', 'fast_share_pct', 2024).
CREATE TABLE long AS
UNPIVOT (SELECT * EXCLUDE (country_name, kind, in_euro_area, is_latest_year, is_corrected) FROM countries)
ON COLUMNS(* EXCLUDE (country, year))
INTO NAME measure VALUE value;

CREATE MACRO val(c, m, y) AS (
    SELECT value FROM long WHERE country = c AND measure = m AND year = y
);

-- The economies in the latest year, the euro area included.
CREATE VIEW last_year AS
SELECT * FROM countries WHERE year = (SELECT last_year FROM years);

-- The instruments that add up to all cashless payments, in the latest year.
CREATE VIEW mix_last_year AS
SELECT * FROM instruments
WHERE level = 'instrument' AND year = (SELECT last_year FROM years);
