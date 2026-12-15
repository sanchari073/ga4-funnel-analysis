-- 08_agg_products.sql
-- Builds: funnel_analytics.agg_products, one row per item_name and one per
-- item_category (the level column says which): sessions viewing, adding to
-- cart and purchasing, item revenue and view-to-purchase rate.
-- Why: this answers "what sells?" and feeds the dashboard's product page.
--
-- Choices I made:
-- * Purchase rows follow the session revenue rule: for a usable
--   transaction_id I keep one copy per session (the earliest purchase event,
--   one row per item position), so a re-fired purchase isn't counted twice.
--   A purchase with no usable id counts on its own.
-- * view_to_purchase_rate = sessions that viewed AND purchased the item /
--   sessions that viewed it, so it can't exceed 1. Some buyers never fired
--   view_item for what they bought; purchase_sessions_without_view counts them.
-- * rankable_by_rate applies my ranking rule: at least 100 viewing sessions,
--   and not a placeholder name. I set the rule before looking at any rates.
-- * Placeholder names ('(not set)', '<Other>', '', NULL) stay as their own
--   rows, flagged, so their volume and revenue stay visible.
-- * Item revenue is item_revenue_in_usd. It is only filled on purchase rows,
--   and is missing on some of those; I report that gap rather than fill it.

CREATE OR REPLACE TABLE funnel_analytics.agg_products AS
WITH items AS (
  SELECT
    session_key,
    event_name,
    event_ts,
    item_index,
    item_name,
    item_category,
    quantity,
    item_revenue_in_usd,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'), NULL, transaction_id) AS txn_id
  FROM funnel_analytics.stg_items
  WHERE item_index IS NOT NULL
),
purchases_dedup AS (
  SELECT * FROM items
  WHERE event_name = 'purchase' AND txn_id IS NOT NULL
  QUALIFY event_ts = MIN(event_ts) OVER (PARTITION BY session_key, txn_id)
      AND ROW_NUMBER() OVER (PARTITION BY session_key, txn_id, item_index ORDER BY event_ts) = 1
  UNION ALL
  SELECT * FROM items
  WHERE event_name = 'purchase' AND txn_id IS NULL
),
rows_used AS (
  SELECT * FROM items WHERE event_name IN ('view_item', 'add_to_cart')
  UNION ALL
  SELECT * FROM purchases_dedup
),
long AS (
  SELECT 'item_name' AS level, item_name AS raw_name, session_key, event_name, quantity, item_revenue_in_usd FROM rows_used
  UNION ALL
  SELECT 'item_category' AS level, item_category AS raw_name, session_key, event_name, quantity, item_revenue_in_usd FROM rows_used
),
per_session AS (
  SELECT
    level,
    raw_name,
    session_key,
    LOGICAL_OR(event_name = 'view_item')                        AS viewed,
    LOGICAL_OR(event_name = 'add_to_cart')                      AS added,
    LOGICAL_OR(event_name = 'purchase')                         AS purchased,
    SUM(IF(event_name = 'purchase', quantity, 0))               AS units,
    SUM(IF(event_name = 'purchase', item_revenue_in_usd, 0))    AS revenue_usd
  FROM long
  GROUP BY level, raw_name, session_key
)
SELECT
  level,
  COALESCE(raw_name, 'NULL')                                           AS name,
  raw_name IS NULL OR raw_name IN ('', '(not set)', '<Other>')         AS is_placeholder,
  COUNTIF(viewed)                                                      AS sessions_viewing,
  COUNTIF(added)                                                       AS sessions_adding_to_cart,
  COUNTIF(purchased)                                                   AS purchase_sessions,
  COUNTIF(purchased AND NOT viewed)                                    AS purchase_sessions_without_view,
  COALESCE(SUM(units), 0)                                              AS units_purchased,
  COALESCE(SUM(revenue_usd), 0)                                        AS item_revenue_usd,
  SAFE_DIVIDE(COUNTIF(viewed AND purchased), COUNTIF(viewed))          AS view_to_purchase_rate,
  COUNTIF(viewed) >= 100
    AND NOT (raw_name IS NULL OR raw_name IN ('', '(not set)', '<Other>')) AS rankable_by_rate
FROM per_session
GROUP BY level, raw_name;
