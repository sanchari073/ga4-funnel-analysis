-- 08a_stg_items.sql
-- Builds: funnel_analytics.stg_items, one row per item on each view_item,
-- add_to_cart and purchase event, read from the raw export.
-- Why: stg_events has no item detail, and product questions need it. This
-- is the one later step that goes back to the raw tables, so I take only the
-- three events and the columns I need, once, and query this table after.
--
-- Choices I made:
-- * LEFT JOIN UNNEST keeps events whose items array is empty (item columns
--   NULL), so I can count them instead of losing them silently.
-- * item_index (position in the items array) and event_ts let me keep one
--   copy of a re-fired purchase when I dedupe on session + transaction_id.
-- * session_key is built exactly as in stg_events.
-- * Clustered, not partitioned by date: sandbox partitions on 2020-21 dates
--   would expire on write, as found in Stage 2.

CREATE OR REPLACE TABLE funnel_analytics.stg_items
CLUSTER BY event_name, item_name
AS
SELECT
  CONCAT(user_pseudo_id, '-', CAST(
    (SELECT MAX(p.value.int_value) FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id')
    AS STRING))                       AS session_key,
  event_name,
  TIMESTAMP_MICROS(event_timestamp)   AS event_ts,
  ecommerce.transaction_id            AS transaction_id,
  item_index,
  it.item_name,
  it.item_category,
  it.price_in_usd,
  it.quantity,
  it.item_revenue_in_usd
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
LEFT JOIN UNNEST(items) AS it WITH OFFSET AS item_index
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
  AND event_name IN ('view_item', 'add_to_cart', 'purchase');
