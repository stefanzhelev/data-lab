-- Every dataset in Eurostat's energy database (the "Energy" folder of the database tree), with the
-- section of the EU energy report (pages/energy/eurostat) that covers its folder. Read from the
-- Eurostat table of contents when the sources run, so new datasets show up after the next refresh.
WITH toc AS (
    SELECT row_number() OVER () AS line, *
    FROM read_csv('https://ec.europa.eu/eurostat/api/dissemination/catalogue/toc/txt?lang=en',
                  delim = '\t', header = true, quote = '"', all_varchar = true)
),
rows AS (
    SELECT line, trim(title) AS title, code, type,
           length(title) - length(ltrim(title)) AS indent,
           "last update of data" AS last_update, "data start" AS data_start, "data end" AS data_end,
           TRY_CAST("values" AS BIGINT) AS n_values
    FROM toc
),
energy AS (  -- the rows between the Energy folder and the next folder at its level
    SELECT r.* FROM rows AS r,
        (SELECT line, indent FROM rows WHERE code = 'nrg' AND type = 'folder') AS nrg
    WHERE r.line > nrg.line
      AND r.line < (SELECT min(line) FROM rows WHERE line > nrg.line AND indent <= nrg.indent)
),
pages(folder, page, page_title, page_order) AS (VALUES
    ('nrg_bal',   'energy-balances',         'Energy balances',            1),
    ('nrg_ren',   'renewable-energy-share',  'Renewable energy share',     2),
    ('nrg_eff',   'energy-efficiency',       'Energy efficiency',          3),
    ('nrg_id',    'import-dependency',       'Import dependency',          4),
    ('nrg_opp',   'oil',                     'Oil and petroleum products', 5),
    ('nrg_ng',    'natural-gas',             'Natural gas',                6),
    ('nrg_eh',    'electricity-and-heat',    'Electricity and heat',       7),
    ('nrg_rw',    'renewables-and-wastes',   'Renewables and wastes',      8),
    ('nrg_sff',   'solid-fossil-fuels',      'Solid fossil fuels',         9),
    ('nrg_h2',    'hydrogen',                'Hydrogen',                   10),
    ('nrg_fec',   'final-energy-consumption','Final energy consumption',   11),
    ('nrg_prc_e', 'electricity-prices',      'Electricity prices',         12),
    ('nrg_prc_',  'electricity-prices',      'Electricity prices',         12),  -- market indicator
    ('nrg_prc_g', 'gas-prices',              'Gas prices',                 13),
    ('nrg_chdd',  'degree-days',             'Heating and cooling degree days', 14)
),
folders AS (SELECT e.line, p.* FROM energy AS e JOIN pages AS p ON p.folder = e.code WHERE e.type = 'folder')
SELECT d.code, d.title,
       arg_max(f.page, f.line)       AS page,
       arg_max(f.page_title, f.line) AS page_title,
       arg_max(f.page_order, f.line) AS page_order,
       arg_max(f.folder, f.line)     AS folder,
       d.data_start, d.data_end, d.n_values,
       strptime(d.last_update, '%d.%m.%Y')::DATE AS last_update,
       'https://ec.europa.eu/eurostat/databrowser/view/' || d.code || '/default/table?lang=en' AS url,
       min(d.line) AS line
FROM energy AS d JOIN folders AS f ON f.line < d.line
WHERE d.type = 'dataset'
GROUP BY d.code, d.title, d.data_start, d.data_end, d.n_values, d.last_update
ORDER BY page_order, line
