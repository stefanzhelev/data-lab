-- Runs after the mart is loaded (tables/), before the page's queries (electricity-transition/).
-- The mart has the columns of lab-input/energy/owid_energy.csv in R2, the file the Evidence and marimo versions read.
CREATE VIEW owid_energy AS SELECT * FROM country_year;

-- The latest year most countries have reported (the newest year is usually incomplete).
CREATE TABLE latest AS
SELECT max(year) AS latest_year FROM (
    SELECT year FROM owid_energy
    WHERE country <> 'World' AND electricity_generation IS NOT NULL
    GROUP BY year HAVING count(*) >= 150
);

-- Electricity by source, one row per country, year and source (TWh).
CREATE VIEW by_source AS
SELECT country, year, electricity_generation, source, twh FROM (
    UNPIVOT (
        SELECT country, year, electricity_generation,
               coal_electricity AS "Coal", gas_electricity AS "Gas", oil_electricity AS "Oil",
               nuclear_electricity AS "Nuclear", hydro_electricity AS "Hydro",
               wind_electricity AS "Wind", solar_electricity AS "Solar",
               other_renewable_electricity AS "Other renewables"
        FROM owid_energy
    ) ON COLUMNS(* EXCLUDE (country, year, electricity_generation)) INTO NAME source VALUE twh
)
WHERE year <= (SELECT latest_year FROM latest);
