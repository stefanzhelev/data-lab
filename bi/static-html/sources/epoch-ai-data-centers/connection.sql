-- Runs after the four marts are loaded (tables/), before the page's queries (ai/ai-data-centers/).

-- The snapshot date: the dataset's "today". Timeline figures after it are planned, not built.
CREATE TABLE snapshot AS SELECT any_value(snapshot_date) AS d FROM data_centers;

-- The months the charts over time cover: from 2022 (little before it) to the end of 2029 (the plans
-- in the data thin out after that).
CREATE TABLE monthly AS
SELECT *, strftime(month_end, '%Y-%m') AS month
FROM capacity_monthly
WHERE month_end BETWEEN DATE '2022-01-31' AND DATE '2029-12-31';

-- Chip owners shown on their own: the six with the most IT power at the end of the plans, plus
-- Undisclosed; the rest are "Other owners". Eight series at most (the palette's eight colours).
CREATE TABLE owner_groups AS
WITH final AS (
    SELECT owner, sum(it_power_mw) AS mw FROM monthly
    WHERE month_end = (SELECT max(month_end) FROM monthly) AND owner <> 'Undisclosed'
    GROUP BY owner
)
SELECT owner, owner AS owner_group FROM final QUALIFY row_number() OVER (ORDER BY mw DESC) <= 6
UNION ALL SELECT 'Undisclosed', 'Undisclosed';

CREATE MACRO owner_group(o) AS coalesce((SELECT owner_group FROM owner_groups WHERE owner = o), 'Other owners');

-- The three measures the build-out charts switch between, from a row of the monthly mart.
CREATE MACRO measure(metric, it_power_mw, h100e, capex_busd) AS CASE metric
    WHEN 'IT power (GW)' THEN it_power_mw / 1000
    WHEN 'H100 equivalents (millions)' THEN h100e / 1e6
    ELSE capex_busd END;
CREATE TABLE metrics AS
SELECT * FROM (VALUES (1, 'IT power (GW)'), (2, 'H100 equivalents (millions)'), (3, 'Capital cost ($bn)')) AS m(i, metric);
