-- Runs after the three marts are loaded (tables/), before the page's queries (fintech/financial-access/).

-- The latest year in FAS, the year ten years before it (the page's comparisons), and the window of
-- "latest" values: a country's most recent value counts if it is from the last three years, since
-- countries report with a lag.
CREATE TABLE years AS
SELECT max(year) AS last_year, max(year) - 10 AS base_year, max(year) - 2 AS recent_from
FROM metrics;

-- Each country's latest value of each metric, if recent.
CREATE VIEW latest AS
SELECT *
FROM metrics
WHERE is_latest AND year >= (SELECT recent_from FROM years);

-- The median over the countries reporting a metric in a year (fas_mart_trends), by metric key.
CREATE MACRO median_of(m, y) AS (SELECT median FROM trends WHERE metric = m AND year = y);
