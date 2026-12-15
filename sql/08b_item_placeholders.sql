-- 08b_item_placeholders.sql
-- Builds: nothing (profile). Per event type: item rows, events with and
-- without items, how many items one event carries (and how often exactly
-- 12), the share of item rows whose name or category is a placeholder
-- ('(not set)', '<Other>', '', NULL), and how often item revenue is missing.
-- Why: product rankings mean little if many rows can't be named, item
-- revenue only reconciles if the field is filled in, and a "view" means less
-- if one view_item event lists many items at once.
-- An event is identified by session_key + event_ts. For view_item and
-- add_to_cart no key holds more than 12 items, so two of those events never
-- share a key.

WITH r AS (
  SELECT
    event_name,
    item_index IS NULL                                                     AS no_items,
    item_name IS NULL OR item_name IN ('', '(not set)', '<Other>')         AS name_placeholder,
    item_category IS NULL OR item_category IN ('', '(not set)', '<Other>') AS category_placeholder,
    item_revenue_in_usd IS NULL                                            AS revenue_null,
    CONCAT(session_key, '|', CAST(event_ts AS STRING))                     AS event_id
  FROM funnel_analytics.stg_items
),
per_event AS (
  SELECT event_name, event_id, COUNT(*) AS n_items
  FROM r
  WHERE NOT no_items
  GROUP BY event_name, event_id
),
event_sizes AS (
  SELECT
    event_name,
    COUNTIF(n_items = 12) AS events_with_12_items,
    MAX(n_items)          AS max_items_per_event
  FROM per_event
  GROUP BY event_name
)
SELECT
  r.event_name,
  COUNTIF(NOT no_items)                                                        AS item_rows,
  COUNTIF(no_items)                                                            AS events_without_items,
  COUNT(DISTINCT IF(NOT no_items, event_id, NULL))                             AS events_with_items,
  ROUND(COUNTIF(NOT no_items) / COUNT(DISTINCT IF(NOT no_items, event_id, NULL)), 2) AS avg_items_per_event,
  ANY_VALUE(es.events_with_12_items)                                           AS events_with_12_items,
  ROUND(100 * ANY_VALUE(es.events_with_12_items) / COUNT(DISTINCT IF(NOT no_items, event_id, NULL)), 2) AS pct_events_with_12_items,
  ANY_VALUE(es.max_items_per_event)                                            AS max_items_per_event,
  COUNTIF(NOT no_items AND name_placeholder)                                   AS name_placeholder_rows,
  ROUND(100 * COUNTIF(NOT no_items AND name_placeholder) / COUNTIF(NOT no_items), 2)     AS pct_name_placeholder,
  COUNTIF(NOT no_items AND category_placeholder)                               AS category_placeholder_rows,
  ROUND(100 * COUNTIF(NOT no_items AND category_placeholder) / COUNTIF(NOT no_items), 2) AS pct_category_placeholder,
  ROUND(100 * COUNTIF(NOT no_items AND revenue_null) / COUNTIF(NOT no_items), 2)         AS pct_item_revenue_null
FROM r
JOIN event_sizes AS es USING (event_name)
GROUP BY r.event_name
ORDER BY r.event_name DESC;
