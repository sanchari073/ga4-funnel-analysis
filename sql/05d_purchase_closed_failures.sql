-- 05d_purchase_closed_failures.sql
-- Builds: nothing (report). Purchase sessions that fail the closed funnel,
-- grouped by the first step where the ordered chain breaks.
-- Why: a session that bought but never "viewed an item first" tells me how
-- much of the closed funnel's loss is real and how much is tracking gaps.
-- "absent" means the session never fired that step; "out of order" means it
-- fired it, but only before the previous step's qualifying time.

WITH failed AS (
  SELECT
    CASE
      WHEN NOT closed_view_item      THEN 1
      WHEN NOT closed_add_to_cart    THEN 2
      WHEN NOT closed_begin_checkout THEN 3
      WHEN NOT closed_shipping       THEN 4
      WHEN NOT closed_payment        THEN 5
      ELSE 6
    END AS first_broken_order,
    CASE
      WHEN NOT closed_view_item      THEN has_view_item
      WHEN NOT closed_add_to_cart    THEN has_add_to_cart
      WHEN NOT closed_begin_checkout THEN has_begin_checkout
      WHEN NOT closed_shipping       THEN has_shipping
      WHEN NOT closed_payment        THEN has_payment
      ELSE has_purchase
    END AS step_fired_somewhere
  FROM funnel_analytics.session_funnel
  WHERE has_purchase AND NOT closed_purchase
)
SELECT
  first_broken_order AS step_order,
  ['view_item', 'add_to_cart', 'begin_checkout', 'add_shipping_info',
   'add_payment_info', 'purchase'][OFFSET(first_broken_order - 1)] AS first_broken_step,
  IF(step_fired_somewhere, 'out of order', 'absent')              AS how,
  COUNT(*)                                                        AS purchase_sessions,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)                AS pct_of_failures
FROM failed
GROUP BY step_order, first_broken_step, how
ORDER BY step_order, how;
