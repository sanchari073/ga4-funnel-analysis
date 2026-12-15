-- 01e_country.sql
-- Builds: nothing (profile). Top 10 geo.country by events, plus the number
-- of distinct country values overall.
-- Why: I want to know how concentrated the traffic is before reading any
-- site-wide rate as "typical", and whether country is usable or mostly placeholder.

WITH by_country AS (
  SELECT
    CASE
      WHEN geo.country IS NULL THEN 'NULL'
      WHEN geo.country = '' THEN "'' (empty)"
      ELSE geo.country
    END AS country,
    IF(geo.country IS NULL OR geo.country IN ('', '<Other>', '(data deleted)', '(not set)'),
       'placeholder', 'real')       AS value_kind,
    COUNT(*)                        AS events,
    COUNT(DISTINCT user_pseudo_id)  AS users
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY country, value_kind
)
SELECT
  country,
  value_kind,
  events,
  ROUND(100 * events / SUM(events) OVER (), 2) AS pct_events,
  users,
  COUNT(*) OVER ()                             AS n_country_values
FROM by_country
QUALIFY ROW_NUMBER() OVER (ORDER BY events DESC) <= 10
ORDER BY events DESC;
