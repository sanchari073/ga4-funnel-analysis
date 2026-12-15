-- 04c_session_checks.sql
-- Builds: nothing (check). One row comparing the sessions table with an
-- independent count taken straight from stg_events.
-- Why: sessions must keep every session and every purchase, and its
-- transaction and revenue totals must reconcile with the raw purchase events
-- under the same rule: a usable transaction_id once per session, and each
-- purchase without a usable id once on its own. The stg side uses DISTINCT on
-- (session, id, revenue), a different route from MAX() in 04_sessions.sql, so
-- if copies inside a session ever disagreed on revenue the two would split.

WITH s AS (
  SELECT * FROM funnel_analytics.sessions
),
p AS (
  SELECT
    session_key,
    transaction_id,
    purchase_revenue_usd,
    transaction_id IS NOT NULL AND transaction_id NOT IN ('', '(not set)') AS usable
  FROM funnel_analytics.stg_events
  WHERE event_name = 'purchase'
),
usable_txns AS (
  SELECT DISTINCT session_key, transaction_id, purchase_revenue_usd
  FROM p
  WHERE usable
)
SELECT
  (SELECT COUNT(*) FROM s)                       AS sessions,
  (SELECT COUNT(DISTINCT session_key) FROM s)    AS distinct_session_keys,
  (SELECT COUNTIF(has_purchase) FROM s)          AS purchase_sessions,
  (SELECT SUM(purchase_events) FROM s)           AS purchase_events,
  (SELECT SUM(transactions) FROM s)              AS transactions,
  (SELECT SUM(no_id_transactions) FROM s)        AS no_id_transactions,
  (SELECT ROUND(SUM(revenue_usd), 2) FROM s)     AS revenue_usd,
  (SELECT COUNT(DISTINCT session_key) FROM p)    AS stg_purchase_sessions,
  (SELECT COUNT(*) FROM p)                       AS stg_purchase_events,
  (SELECT COUNT(*) FROM usable_txns)
    + (SELECT COUNTIF(NOT usable) FROM p)        AS stg_transactions,
  (SELECT COUNTIF(NOT usable) FROM p)            AS stg_no_id_transactions,
  ROUND((SELECT SUM(purchase_revenue_usd) FROM usable_txns)
    + (SELECT SUM(IF(NOT usable, purchase_revenue_usd, 0)) FROM p), 2) AS stg_revenue_usd;
