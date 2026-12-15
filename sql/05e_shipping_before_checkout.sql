-- 05e_shipping_before_checkout.sql
-- Builds: nothing (diagnostic). For the purchase sessions whose closed
-- funnel breaks because add_shipping_info fired only before begin_checkout:
-- seconds from the session's first add_shipping_info to its first
-- begin_checkout.
-- Why: if the two events land within a second or so of each other, the
-- "out of order" break is more likely the order events were logged in than
-- a shopper entering shipping details before starting checkout.
-- gap_seconds > 0 means add_shipping_info came first.

WITH target AS (
  -- The same group as the "add_shipping_info / out of order" row in 05d.
  SELECT session_key
  FROM funnel_analytics.session_funnel
  WHERE has_purchase AND NOT closed_purchase
    AND closed_begin_checkout AND NOT closed_shipping AND has_shipping
),
firsts AS (
  SELECT
    e.session_key,
    MIN(IF(e.event_name = 'add_shipping_info', e.event_ts, NULL)) AS first_shipping,
    MIN(IF(e.event_name = 'begin_checkout', e.event_ts, NULL))    AS first_checkout
  FROM funnel_analytics.stg_events AS e
  JOIN target AS t USING (session_key)
  WHERE e.event_name IN ('add_shipping_info', 'begin_checkout')
  GROUP BY e.session_key
),
gaps AS (
  SELECT TIMESTAMP_DIFF(first_checkout, first_shipping, MICROSECOND) / 1e6 AS gap_seconds
  FROM firsts
),
pct AS (
  -- Exact percentiles; there are only about a thousand rows.
  SELECT
    gap_seconds,
    PERCENTILE_CONT(gap_seconds, 0.5) OVER () AS p50,
    PERCENTILE_CONT(gap_seconds, 0.9) OVER () AS p90
  FROM gaps
)
SELECT
  COUNT(*)                                                  AS sessions,
  COUNTIF(gap_seconds > 0)                                  AS shipping_first,
  COUNTIF(gap_seconds = 0)                                  AS same_timestamp,
  COUNTIF(gap_seconds < 0)                                  AS checkout_first,
  ROUND(MIN(gap_seconds), 4)                                AS min_seconds,
  ROUND(ANY_VALUE(p50), 4)                                  AS median_seconds,
  ROUND(ANY_VALUE(p90), 4)                                  AS p90_seconds,
  ROUND(MAX(gap_seconds), 4)                                AS max_seconds,
  ROUND(100 * COUNTIF(ABS(gap_seconds) < 1) / COUNT(*), 2)  AS pct_under_1s,
  ROUND(100 * COUNTIF(ABS(gap_seconds) < 5) / COUNT(*), 2)  AS pct_under_5s
FROM pct;
