-- 03c_repeated_transactions.sql
-- Builds: nothing (check). For each transaction_id that appears on more than
-- one purchase event: is it confined to one session, and is the revenue the
-- same on every copy?
-- Why: this tells me whether repeats look like re-fired tags (same session,
-- same revenue: safe to count once) or something else before I fix the
-- revenue rule. Only usable ids count: not NULL, '' or '(not set)'.

WITH p AS (
  SELECT transaction_id, session_key, user_pseudo_id, purchase_revenue_usd
  FROM funnel_analytics.stg_events
  WHERE event_name = 'purchase'
    AND transaction_id IS NOT NULL
    AND transaction_id NOT IN ('', '(not set)')
),
t AS (
  SELECT
    transaction_id,
    COUNT(*)                                            AS n_events,
    COUNT(DISTINCT session_key)                         AS n_sessions,
    COUNT(DISTINCT user_pseudo_id)                      AS n_users,
    MIN(purchase_revenue_usd) = MAX(purchase_revenue_usd) AS same_revenue
  FROM p
  GROUP BY transaction_id
  HAVING COUNT(*) > 1
)
SELECT
  COUNT(*)                                            AS repeated_txn_ids,
  SUM(n_events)                                       AS purchase_events_on_them,
  COUNTIF(n_sessions = 1)                             AS all_copies_same_session,
  COUNTIF(n_sessions > 1)                             AS copies_span_sessions,
  COUNTIF(n_sessions > 1 AND n_users = 1)             AS span_sessions_same_user,
  COUNTIF(n_users > 1)                                AS span_users,
  COUNTIF(same_revenue)                               AS identical_revenue,
  COUNTIF(NOT same_revenue)                           AS revenue_differs,
  COUNTIF(n_sessions = 1 AND same_revenue)            AS same_session_identical_revenue,
  COUNTIF(n_sessions = 1 AND NOT same_revenue)        AS same_session_revenue_differs,
  COUNTIF(n_sessions > 1 AND same_revenue)            AS span_sessions_identical_revenue,
  COUNTIF(n_sessions > 1 AND NOT same_revenue)        AS span_sessions_revenue_differs
FROM t;
