-- 09_dq_checks.sql
-- Builds: nothing (check). One row of data-quality facts, recomputed from
-- the staging and session tables, for the data-quality table in Stage 6b.
-- Why: each of these limits what I can conclude somewhere in the analysis.
-- I recompute them here instead of copying numbers from earlier stages, so
-- the table can't drift from the data. (Shares that are already saved in
-- results.json, such as the unknown-channel share, I read from there.)
--
-- Definitions I use:
-- * A usable transaction_id is not NULL, '' or '(not set)'.
-- * Transactions follow the sessions-table rule: a usable id once per
--   session, each no-id purchase on its own.
-- * The early no-id period is every day before the first purchase with a
--   usable id.
-- * An item list's size is the number of item rows on one event
--   (session_key + event_ts), as in 08b.

WITH ev AS (
  SELECT
    session_key,
    user_pseudo_id,
    event_date,
    event_name,
    user_first_medium,
    purchase_revenue_usd,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'), NULL, transaction_id) AS txn_id
  FROM funnel_analytics.stg_events
),
purchases AS (
  SELECT * FROM ev WHERE event_name = 'purchase'
),
repeated AS (
  SELECT
    txn_id,
    COUNT(DISTINCT session_key)    AS n_sessions,
    COUNT(DISTINCT user_pseudo_id) AS n_users
  FROM purchases
  WHERE txn_id IS NOT NULL
  GROUP BY txn_id
  HAVING COUNT(*) > 1
),
txns AS (
  SELECT FALSE AS no_id, MAX(purchase_revenue_usd) AS revenue_usd
  FROM purchases WHERE txn_id IS NOT NULL
  GROUP BY session_key, txn_id
  UNION ALL
  SELECT TRUE AS no_id, purchase_revenue_usd AS revenue_usd
  FROM purchases WHERE txn_id IS NULL
),
first_id AS (
  SELECT MIN(event_date) AS first_date FROM purchases WHERE txn_id IS NOT NULL
),
session_starts AS (
  SELECT session_key, COUNTIF(event_name = 'session_start') AS n_starts
  FROM ev
  GROUP BY session_key
),
first_touch AS (
  -- DISTINCT keeps NULL and '' as separate values, like my Stage 1 profile.
  SELECT DISTINCT user_pseudo_id, user_first_medium FROM ev
),
view_lists AS (
  SELECT
    CONCAT(session_key, '|', CAST(event_ts AS STRING)) AS event_id,
    COUNTIF(item_index IS NOT NULL)                    AS n_items
  FROM funnel_analytics.stg_items
  WHERE event_name = 'view_item'
  GROUP BY event_id
)
SELECT
  -- Purchases without begin_checkout in the same session.
  (SELECT COUNTIF(has_purchase) FROM funnel_analytics.session_funnel)                          AS purchase_sessions,
  (SELECT COUNTIF(has_purchase AND NOT has_begin_checkout) FROM funnel_analytics.session_funnel) AS purchase_sessions_without_checkout,
  -- Repeated transaction_ids.
  (SELECT COUNT(*) FROM repeated)                                     AS repeated_txn_ids,
  (SELECT COUNTIF(n_sessions = 1) FROM repeated)                      AS repeated_same_session,
  (SELECT COUNTIF(n_users > 1) FROM repeated)                         AS repeated_across_users,
  -- Purchases with no usable id, and the early period with none at all.
  (SELECT COUNT(*) FROM purchases)                                    AS purchase_events,
  (SELECT COUNTIF(txn_id IS NULL) FROM purchases)                     AS no_id_purchase_events,
  (SELECT MIN(event_date) FROM purchases)                             AS first_purchase_date,
  (SELECT first_date FROM first_id)                                   AS first_date_with_txn_id,
  (SELECT COUNTIF(event_date < (SELECT first_date FROM first_id)) FROM purchases) AS purchases_before_first_id,
  (SELECT COUNTIF(txn_id IS NULL AND event_date >= (SELECT first_date FROM first_id)) FROM purchases) AS no_id_purchases_after,
  -- $0 transactions.
  (SELECT COUNT(*) FROM txns)                                         AS transactions,
  (SELECT COUNTIF(revenue_usd = 0) FROM txns)                         AS zero_revenue_transactions,
  (SELECT COUNTIF(revenue_usd = 0 AND no_id) FROM txns)               AS zero_revenue_no_id_transactions,
  -- session_start coverage.
  (SELECT COUNT(*) FROM session_starts)                               AS sessions,
  (SELECT COUNTIF(n_starts = 0) FROM session_starts)                  AS sessions_without_session_start,
  (SELECT COUNTIF(n_starts >= 2) FROM session_starts)                 AS sessions_2plus_session_start,
  -- First-touch medium: user shares by value, summed.
  (SELECT COUNT(DISTINCT user_pseudo_id) FROM ev)                     AS users,
  (SELECT COUNT(*) FROM first_touch)                                  AS user_medium_pairs,
  (SELECT COUNT(*) FROM (SELECT user_pseudo_id FROM first_touch GROUP BY 1 HAVING COUNT(*) > 1)) AS users_2plus_first_mediums,
  -- view_item item lists.
  (SELECT COUNTIF(n_items = 0) FROM view_lists)                       AS view_item_events_without_items,
  (SELECT COUNTIF(n_items > 0) FROM view_lists)                       AS view_item_events_with_items,
  (SELECT COUNTIF(n_items = 12) FROM view_lists)                      AS view_item_events_with_12_items;
