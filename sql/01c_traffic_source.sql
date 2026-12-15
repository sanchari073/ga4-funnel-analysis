-- 01c_traffic_source.sql
-- Builds: nothing (profile). Distribution of traffic_source.medium and
-- traffic_source.source.
-- Why: traffic_source is USER-LEVEL FIRST-TOUCH acquisition (how the user
-- first arrived), not the source of each session. I profile it because it's
-- the fallback channel field if event-level source/medium turn out to be
-- missing. Placeholders (<Other>, (data deleted), NULL, '') are labelled
-- separately so I can see how much of the field is unusable.
-- I count users as well as events, since the field describes users.

WITH base AS (
  SELECT
    user_pseudo_id,
    traffic_source.medium AS medium,
    traffic_source.source AS source
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
),
long AS (
  SELECT 'medium' AS field, medium AS raw_value, user_pseudo_id FROM base
  UNION ALL
  SELECT 'source' AS field, source AS raw_value, user_pseudo_id FROM base
),
total_users AS (
  SELECT COUNT(DISTINCT user_pseudo_id) AS n FROM base
)
SELECT
  field,
  CASE
    WHEN raw_value IS NULL THEN 'NULL'
    WHEN raw_value = '' THEN "'' (empty)"
    ELSE raw_value
  END AS value,
  IF(raw_value IS NULL OR raw_value IN ('', '<Other>', '(data deleted)'),
     'placeholder', 'real')                                       AS value_kind,
  COUNT(*)                                                        AS events,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY field), 2) AS pct_events,
  COUNT(DISTINCT user_pseudo_id)                                  AS users,
  ROUND(100 * COUNT(DISTINCT user_pseudo_id) / ANY_VALUE(t.n), 2) AS pct_users
FROM long
CROSS JOIN total_users AS t
GROUP BY field, value, value_kind
ORDER BY field, value_kind DESC, events DESC;
