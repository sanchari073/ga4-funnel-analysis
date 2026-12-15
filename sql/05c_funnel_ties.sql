-- 05c_funnel_ties.sql
-- Builds: nothing (report). Per closed step, how many sessions reached it
-- with a qualifying time equal to the previous step's (a timestamp tie).
-- Why: my closed rule uses >=, so ties count as in order. If ties were a
-- large share of a step, the order between those two steps would be
-- unknowable, and I want that size on the record.

SELECT step_order, step, closed_sessions, tied_with_previous,
       ROUND(100 * tied_with_previous / NULLIF(closed_sessions, 0), 2) AS pct_tied
FROM (
  SELECT
    COUNTIF(closed_add_to_cart)     AS c2, COUNTIF(ts_add_to_cart = ts_view_item)        AS t2,
    COUNTIF(closed_begin_checkout)  AS c3, COUNTIF(ts_begin_checkout = ts_add_to_cart)   AS t3,
    COUNTIF(closed_shipping)        AS c4, COUNTIF(ts_shipping = ts_begin_checkout)      AS t4,
    COUNTIF(closed_payment)         AS c5, COUNTIF(ts_payment = ts_shipping)             AS t5,
    COUNTIF(closed_purchase)        AS c6, COUNTIF(ts_purchase = ts_payment)             AS t6
  FROM funnel_analytics.session_funnel
),
UNNEST([
  STRUCT(2 AS step_order, 'add_to_cart' AS step, c2 AS closed_sessions, t2 AS tied_with_previous),
  (3, 'begin_checkout', c3, t3),
  (4, 'add_shipping_info', c4, t4),
  (5, 'add_payment_info', c5, t5),
  (6, 'purchase', c6, t6)
])
ORDER BY step_order;
