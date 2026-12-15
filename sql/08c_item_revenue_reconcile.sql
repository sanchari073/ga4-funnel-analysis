-- 08c_item_revenue_reconcile.sql
-- Builds: nothing (check). Item-level revenue next to session-level revenue.
-- Why: the two come from different fields (item_revenue_in_usd on each item
-- vs purchase_revenue_in_usd on the event), so I expect a gap. I measure it
-- and break out the parts I can explain instead of forcing a match.

WITH items AS (
  SELECT
    session_key, event_ts, item_index, item_name, item_revenue_in_usd,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'), NULL, transaction_id) AS txn_id
  FROM funnel_analytics.stg_items
  WHERE event_name = 'purchase' AND item_index IS NOT NULL
),
dedup AS (
  SELECT * FROM items
  WHERE txn_id IS NOT NULL
  QUALIFY event_ts = MIN(event_ts) OVER (PARTITION BY session_key, txn_id)
      AND ROW_NUMBER() OVER (PARTITION BY session_key, txn_id, item_index ORDER BY event_ts) = 1
  UNION ALL
  SELECT * FROM items WHERE txn_id IS NULL
)
SELECT
  (SELECT ROUND(SUM(revenue_usd), 2) FROM funnel_analytics.sessions)                          AS session_revenue_usd,
  (SELECT ROUND(SUM(item_revenue_usd), 2) FROM funnel_analytics.agg_products WHERE level = 'item_name')     AS agg_item_revenue_usd,
  (SELECT ROUND(SUM(item_revenue_usd), 2) FROM funnel_analytics.agg_products WHERE level = 'item_category') AS agg_category_revenue_usd,
  (SELECT ROUND(SUM(item_revenue_in_usd), 2) FROM dedup)                                      AS item_revenue_deduped_usd,
  (SELECT ROUND(SUM(item_revenue_in_usd), 2) FROM items)                                      AS item_revenue_before_dedupe_usd,
  (SELECT COUNT(*) FROM dedup)                                                                AS purchase_item_rows_deduped,
  (SELECT COUNTIF(item_revenue_in_usd IS NULL) FROM dedup)                                    AS rows_missing_item_revenue,
  (SELECT COUNTIF(item_revenue_in_usd IS NULL AND (item_name IS NULL OR item_name IN ('', '(not set)', '<Other>'))) FROM dedup) AS missing_revenue_on_placeholder_names;
