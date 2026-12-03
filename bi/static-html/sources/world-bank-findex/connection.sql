-- Runs after the two marts are loaded (tables/), before the page's queries (fintech/global-findex/).

-- The latest survey round and the first.
CREATE TABLE rounds AS
SELECT max(wave) AS last_wave, min(wave) AS first_wave FROM indicators;

-- The countries' values in the latest round (shares 0-1), one row per country and indicator.
CREATE VIEW last_round AS
SELECT * FROM indicators
WHERE kind = 'country' AND wave = (SELECT last_wave FROM rounds);

-- An aggregate's share (World, Developing economies, a region or income group), by its code, indicator
-- and round, in percent.
CREATE MACRO pct_of(e, ind, w) AS (
    SELECT 100 * value FROM indicators WHERE economy = e AND indicator = ind AND wave = w
);

-- The developing regions and the high-income economies, in the World Bank's order, for the charts by
-- region; and the income groups, poorest first.
CREATE TABLE regions AS
SELECT * FROM (VALUES
    (1, 'SSA'), (2, 'SAS'), (3, 'MNA'), (4, 'LAC'), (5, 'EAP'), (6, 'ECA'), (7, 'HIC')
) AS t(ord, economy);
CREATE TABLE income_groups AS
SELECT * FROM (VALUES (1, 'LIC'), (2, 'LMC'), (3, 'UMC'), (4, 'HIC')) AS t(ord, economy);
