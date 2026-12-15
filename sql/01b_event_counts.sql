-- 01b_event_counts.sql
-- Builds: nothing (profile). Event volume by event_name, with the spec's
-- funnel steps marked.
-- Why: the funnel only works if the GA4 e-commerce events actually exist.
-- I full-join against the spec's step list so a missing step shows up as
-- a row with 0 events instead of silently disappearing.

WITH counts AS (
  SELECT
    event_name,
    COUNT(*) AS events
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  GROUP BY event_name
),
spec_funnel AS (
  SELECT * FROM UNNEST([
    STRUCT('session_start' AS event_name, 1 AS step),
    ('view_item', 2),
    ('add_to_cart', 3),
    ('begin_checkout', 4),
    ('add_shipping_info', 5),
    ('add_payment_info', 6),
    ('purchase', 7)
  ])
)
SELECT
  COALESCE(c.event_name, f.event_name)                          AS event_name,
  f.step                                                        AS spec_funnel_step,
  c.event_name IS NOT NULL                                      AS in_data,
  COALESCE(c.events, 0)                                         AS events,
  ROUND(100 * COALESCE(c.events, 0) / SUM(c.events) OVER (), 2) AS pct_of_events
FROM counts AS c
FULL OUTER JOIN spec_funnel AS f
  ON c.event_name = f.event_name
ORDER BY f.step IS NULL, f.step, events DESC;
