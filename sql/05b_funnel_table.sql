-- 05b_funnel_table.sql
-- Builds: nothing (report). The whole-site funnel for both definitions:
-- sessions at each step, % of the previous step and % of the top.
-- Why: this is the answer to "where do shoppers drop off?" before any
-- channel or device split. The top row is every session.

WITH counts AS (
  SELECT
    COUNT(*)                       AS all_sessions,
    COUNTIF(has_view_item)         AS o1, COUNTIF(closed_view_item)      AS c1,
    COUNTIF(has_add_to_cart)       AS o2, COUNTIF(closed_add_to_cart)    AS c2,
    COUNTIF(has_begin_checkout)    AS o3, COUNTIF(closed_begin_checkout) AS c3,
    COUNTIF(has_shipping)          AS o4, COUNTIF(closed_shipping)       AS c4,
    COUNTIF(has_payment)           AS o5, COUNTIF(closed_payment)        AS c5,
    COUNTIF(has_purchase)          AS o6, COUNTIF(closed_purchase)       AS c6
  FROM funnel_analytics.session_funnel
),
long AS (
  SELECT definition, step_order, step, sessions
  FROM counts,
  UNNEST([
    STRUCT('open' AS definition, 0 AS step_order, 'session' AS step, all_sessions AS sessions),
    ('open', 1, 'view_item', o1), ('open', 2, 'add_to_cart', o2), ('open', 3, 'begin_checkout', o3),
    ('open', 4, 'add_shipping_info', o4), ('open', 5, 'add_payment_info', o5), ('open', 6, 'purchase', o6),
    ('closed', 0, 'session', all_sessions),
    ('closed', 1, 'view_item', c1), ('closed', 2, 'add_to_cart', c2), ('closed', 3, 'begin_checkout', c3),
    ('closed', 4, 'add_shipping_info', c4), ('closed', 5, 'add_payment_info', c5), ('closed', 6, 'purchase', c6)
  ])
)
SELECT
  definition,
  step_order,
  step,
  sessions,
  ROUND(100 * sessions / LAG(sessions) OVER (PARTITION BY definition ORDER BY step_order), 2) AS pct_of_previous,
  ROUND(100 * sessions / FIRST_VALUE(sessions) OVER (PARTITION BY definition ORDER BY step_order), 2) AS pct_of_top
FROM long
ORDER BY definition DESC, step_order;
