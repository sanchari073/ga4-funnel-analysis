-- 09d_device_funnel.sql
-- Builds: nothing (read for Stage 6). Open funnel by device_category and
-- step, over all sessions.
-- Why: the device comparison needs, for each step, the open count (what the
-- funnel shows) and the nested count (sessions at the previous step that
-- also reached this one), because a z-test needs successes that are a
-- subset of the trials. The two agree closely except at begin_checkout,
-- where many checkout sessions never fired add_to_cart.
-- purchase_after_checkout counts sessions with both begin_checkout and
-- purchase, to check the checkout-to-purchase gap against its nested form.

WITH d AS (
  SELECT
    device_category,
    COUNT(*)                                          AS n0,
    COUNTIF(has_view_item)                            AS n1,
    COUNTIF(has_add_to_cart)                          AS n2,
    COUNTIF(has_begin_checkout)                       AS n3,
    COUNTIF(has_shipping)                             AS n4,
    COUNTIF(has_payment)                              AS n5,
    COUNTIF(has_purchase)                             AS n6,
    COUNTIF(has_add_to_cart AND has_view_item)        AS b2,
    COUNTIF(has_begin_checkout AND has_add_to_cart)   AS b3,
    COUNTIF(has_shipping AND has_begin_checkout)      AS b4,
    COUNTIF(has_payment AND has_shipping)             AS b5,
    COUNTIF(has_purchase AND has_payment)             AS b6,
    COUNTIF(has_purchase AND has_begin_checkout)      AS purchase_after_checkout
  FROM funnel_analytics.session_funnel
  GROUP BY device_category
)
SELECT
  device_category,
  st.step_order,
  st.step,
  st.prev_sessions,
  st.step_sessions,
  st.nested_sessions,
  n3 AS begin_checkout_sessions,
  purchase_after_checkout
FROM d,
UNNEST([
  STRUCT(1 AS step_order, 'view_item' AS step, n0 AS prev_sessions, n1 AS step_sessions, n1 AS nested_sessions),
  (2, 'add_to_cart',       n1, n2, b2),
  (3, 'begin_checkout',    n2, n3, b3),
  (4, 'add_shipping_info', n3, n4, b4),
  (5, 'add_payment_info',  n4, n5, b5),
  (6, 'purchase',          n5, n6, b6)
]) AS st
ORDER BY device_category, st.step_order;
