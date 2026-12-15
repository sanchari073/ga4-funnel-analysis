-- 01f_purchases.sql
-- Builds: nothing (profile). One row of purchase-event quality checks.
-- Why: revenue numbers later depend on purchase events having revenue and a
-- usable transaction_id. If transaction_ids repeat, summing revenue per
-- event would double count, so I need to know how often that happens.
-- I treat NULL, '' and '(not set)' as "no transaction_id".

WITH p AS (
  SELECT
    ecommerce.purchase_revenue_in_usd AS revenue_usd,
    NULLIF(NULLIF(ecommerce.transaction_id, ''), '(not set)') AS txn_id,
    ecommerce.transaction_id AS raw_txn_id
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND event_name = 'purchase'
),
txn AS (
  SELECT txn_id, COUNT(*) AS n_events
  FROM p
  WHERE txn_id IS NOT NULL
  GROUP BY txn_id
)
SELECT
  (SELECT COUNT(*) FROM p)                                          AS purchase_events,
  (SELECT COUNTIF(revenue_usd IS NOT NULL) FROM p)                  AS events_with_revenue,
  (SELECT ROUND(100 * COUNTIF(revenue_usd IS NOT NULL) / COUNT(*), 2) FROM p) AS pct_with_revenue,
  (SELECT COUNTIF(revenue_usd > 0) FROM p)                          AS events_with_positive_revenue,
  (SELECT COUNTIF(txn_id IS NOT NULL) FROM p)                       AS events_with_txn_id,
  (SELECT ROUND(100 * COUNTIF(txn_id IS NOT NULL) / COUNT(*), 2) FROM p) AS pct_with_txn_id,
  (SELECT COUNTIF(raw_txn_id = '(not set)') FROM p)                 AS events_txn_not_set,
  (SELECT COUNTIF(raw_txn_id IS NULL OR raw_txn_id = '') FROM p)    AS events_txn_null_or_empty,
  (SELECT COUNT(*) FROM txn)                                        AS distinct_txn_ids,
  (SELECT COUNTIF(n_events > 1) FROM txn)                           AS txn_ids_repeated,
  (SELECT COALESCE(SUM(IF(n_events > 1, n_events, 0)), 0) FROM txn) AS events_on_repeated_txn_ids;
