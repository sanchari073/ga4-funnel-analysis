-- 07c_weekly_transactions.sql
-- Builds: nothing (diagnostic). Per ISO week, at the transaction level:
-- transactions, how many carry $0 revenue, the median transaction revenue,
-- and the share of revenue that comes from purchases with no usable
-- transaction_id.
-- Why: the week starting 2021-01-25 averages about $15 per transaction
-- against $52 to $75 elsewhere. Before saying anything about it I want to
-- see whether that comes from many $0 transactions, from a lower typical
-- order, or from the no-id purchases.
-- Transactions follow the sessions-table rule: a usable transaction_id once
-- per session (MAX revenue across its copies), and each no-id purchase on its own.

WITH p AS (
  SELECT
    session_key,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'), NULL, transaction_id) AS txn_id,
    purchase_revenue_usd
  FROM funnel_analytics.stg_events
  WHERE event_name = 'purchase'
),
txns AS (
  SELECT session_key, FALSE AS no_id, MAX(purchase_revenue_usd) AS revenue_usd
  FROM p WHERE txn_id IS NOT NULL
  GROUP BY session_key, txn_id
  UNION ALL
  SELECT session_key, TRUE AS no_id, purchase_revenue_usd AS revenue_usd
  FROM p WHERE txn_id IS NULL
),
weekly AS (
  SELECT
    DATE_TRUNC(s.session_date, ISOWEEK) AS week_start,
    t.no_id,
    t.revenue_usd,
    PERCENTILE_CONT(t.revenue_usd, 0.5) OVER (PARTITION BY DATE_TRUNC(s.session_date, ISOWEEK)) AS median_txn
  FROM txns AS t
  JOIN funnel_analytics.sessions AS s USING (session_key)
)
SELECT
  week_start,
  COUNT(*)                                                       AS transactions,
  COUNTIF(revenue_usd = 0)                                       AS zero_revenue_transactions,
  ROUND(100 * COUNTIF(revenue_usd = 0) / COUNT(*), 2)            AS pct_zero_revenue,
  ROUND(ANY_VALUE(median_txn), 2)                                AS median_txn_revenue_usd,
  ROUND(SUM(revenue_usd) / COUNT(*), 2)                          AS aov_usd,
  COUNTIF(no_id)                                                 AS no_id_transactions,
  COUNTIF(no_id AND revenue_usd = 0)                             AS zero_revenue_no_id_transactions,
  ROUND(100 * SAFE_DIVIDE(SUM(IF(no_id, revenue_usd, 0)), SUM(revenue_usd)), 2) AS pct_revenue_from_no_id,
  ROUND(SUM(revenue_usd), 2)                                     AS revenue_usd
FROM weekly
GROUP BY week_start
ORDER BY week_start;
