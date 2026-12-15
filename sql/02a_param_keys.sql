-- 02a_param_keys.sql
-- Builds: nothing (discovery). For each event_name, every event_params key
-- and the share of that event's rows that carry it.
-- Why: the session and channel logic depends on which keys exist at event
-- level (ga_session_id, source, medium, campaign, page_location) and on which
-- events. I take DISTINCT keys per event so a repeated key isn't double counted.

WITH ev AS (
  SELECT event_name, event_params
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
),
totals AS (
  SELECT event_name, COUNT(*) AS events
  FROM ev
  GROUP BY event_name
),
keys AS (
  SELECT event_name, key, COUNT(*) AS events_with_key
  FROM ev,
    UNNEST(ARRAY(SELECT DISTINCT p.key FROM UNNEST(event_params) AS p)) AS key
  GROUP BY event_name, key
)
SELECT
  k.event_name,
  k.key,
  k.events_with_key,
  t.events,
  ROUND(100 * k.events_with_key / t.events, 2) AS pct_of_event
FROM keys AS k
JOIN totals AS t USING (event_name)
ORDER BY k.event_name, k.events_with_key DESC, k.key;
