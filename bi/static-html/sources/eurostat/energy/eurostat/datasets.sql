-- The "Datasets" table at the end of every section: the Eurostat datasets in its group, from the
-- Eurostat table of contents. The page links each code to the Eurostat data browser.
SELECT page, code, title, data_start || '–' || data_end AS coverage, strftime(last_update, '%Y-%m-%d') AS last_update
FROM catalog ORDER BY page_order, line
