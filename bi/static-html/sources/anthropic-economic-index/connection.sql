-- Runs after the four marts are loaded (tables/), before the page's queries
-- (ai/anthropic-economic-index/). Display names shared by the queries.

-- The periods in date order, with a short axis label: weekly releases cover one week, the monthly
-- release a calendar month.
CREATE TABLE periods AS
SELECT DISTINCT date_start, cadence, period_label,
       CASE cadence WHEN 'month' THEN period_label ELSE strftime(date_start, '%b %Y') || ' (wk)' END AS period
FROM global_trends;

CREATE MACRO source_name(source_id) AS CASE source_id WHEN 'claude_ai' THEN 'Claude.ai' ELSE '1P API' END;
