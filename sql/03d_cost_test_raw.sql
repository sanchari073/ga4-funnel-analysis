-- 03d_cost_test_raw.sql
-- Builds: nothing (cost test). The same question as 03d_cost_test_stg.sql,
-- asked of the raw export. I only dry-run this one, to compare scan sizes.

WITH e AS (
  SELECT
    CONCAT(user_pseudo_id, '-', CAST(
      (SELECT MAX(p.value.int_value) FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS STRING)) AS session_key,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'medium') AS param_medium,
    event_name
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
)
SELECT
  COUNT(DISTINCT session_key) AS sessions,
  COUNT(DISTINCT IF(param_medium IS NOT NULL
                    AND param_medium NOT IN ('', '<Other>', '(data deleted)'),
                    session_key, NULL)) AS sessions_with_real_medium,
  COUNT(DISTINCT IF(event_name = 'purchase', session_key, NULL)) AS purchase_sessions
FROM e;
