-- 09a_channel_summary.sql
-- Builds: nothing (read for Stage 6). One row per group under two channel
-- definitions: channel_group (session level, my headline) and
-- acquisition_channel (user first touch, my robustness check).
-- Why: the channel tests and intervals need only counts and sums per group;
-- the per-session revenue for the bootstrap comes from 09b.
--
-- Choices I made:
-- * Transactions follow the sessions-table rule: a usable transaction_id
--   once per session (MAX revenue across its copies), and each purchase
--   with no usable id on its own. I recount them here so I can also count
--   the $0 ones, which the sessions table doesn't keep.
-- * purchase_sessions_with_revenue counts purchase sessions whose revenue is
--   above $0, for the sensitivity check that drops $0 transactions.
-- * outside_baseline marks the groups I describe but never test. For
--   channel_group that includes Other: it is all email (197 sessions), and
--   I don't analyze email as a channel.

WITH p AS (
  SELECT
    session_key,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'), NULL, transaction_id) AS txn_id,
    purchase_revenue_usd
  FROM funnel_analytics.stg_events
  WHERE event_name = 'purchase'
),
txns AS (
  SELECT session_key, MAX(purchase_revenue_usd) AS revenue_usd
  FROM p WHERE txn_id IS NOT NULL
  GROUP BY session_key, txn_id
  UNION ALL
  SELECT session_key, purchase_revenue_usd AS revenue_usd
  FROM p WHERE txn_id IS NULL
),
zero_txn AS (
  SELECT session_key, COUNTIF(revenue_usd = 0) AS zero_revenue_transactions
  FROM txns
  GROUP BY session_key
),
s AS (
  SELECT
    s.channel_group,
    s.acquisition_channel,
    s.has_purchase,
    s.transactions,
    COALESCE(z.zero_revenue_transactions, 0) AS zero_revenue_transactions,
    s.no_id_transactions,
    s.revenue_usd
  FROM funnel_analytics.sessions AS s
  LEFT JOIN zero_txn AS z USING (session_key)
),
both_defs AS (
  SELECT 'channel_group' AS definition, channel_group AS channel,
         channel_group IN ('Self-referral', 'Obfuscated', 'No session source', 'Other') AS outside_baseline,
         * EXCEPT (channel_group, acquisition_channel)
  FROM s
  UNION ALL
  SELECT 'acquisition_channel', acquisition_channel,
         acquisition_channel IN ('Self-referral', 'Obfuscated', 'No first-touch source'),
         * EXCEPT (channel_group, acquisition_channel)
  FROM s
)
SELECT
  definition,
  channel,
  outside_baseline,
  COUNT(*)                                  AS sessions,
  COUNTIF(has_purchase)                     AS purchase_sessions,
  COUNTIF(has_purchase AND revenue_usd > 0) AS purchase_sessions_with_revenue,
  SUM(transactions)                         AS transactions,
  SUM(zero_revenue_transactions)            AS zero_revenue_transactions,
  SUM(no_id_transactions)                   AS no_id_transactions,
  SUM(revenue_usd)                          AS revenue_usd
FROM both_defs
GROUP BY definition, channel, outside_baseline
ORDER BY definition, outside_baseline, sessions DESC;
