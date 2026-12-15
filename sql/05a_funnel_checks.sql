-- 05a_funnel_checks.sql
-- Builds: nothing (check). One row of integrity checks on session_funnel.
-- Why: the closed funnel is only trustworthy if a closed step always implies
-- the open step, and if the closed counts can only shrink down the funnel.
-- Every *_violations column must be 0.

SELECT
  COUNT(*)                     AS row_count,
  COUNT(DISTINCT session_key)  AS distinct_sessions,
  COUNTIF(has_purchase)        AS open_purchase_sessions,
  -- A closed step without its open step would mean I invented an event.
  COUNTIF(closed_view_item AND NOT has_view_item)
    + COUNTIF(closed_add_to_cart AND NOT has_add_to_cart)
    + COUNTIF(closed_begin_checkout AND NOT has_begin_checkout)
    + COUNTIF(closed_shipping AND NOT has_shipping)
    + COUNTIF(closed_payment AND NOT has_payment)
    + COUNTIF(closed_purchase AND NOT has_purchase)        AS closed_without_open_violations,
  -- A closed step without the closed step before it would break the order.
  COUNTIF(closed_add_to_cart AND NOT closed_view_item)
    + COUNTIF(closed_begin_checkout AND NOT closed_add_to_cart)
    + COUNTIF(closed_shipping AND NOT closed_begin_checkout)
    + COUNTIF(closed_payment AND NOT closed_shipping)
    + COUNTIF(closed_purchase AND NOT closed_payment)      AS closed_increase_violations,
  -- Qualifying times must never go backwards.
  COUNTIF(ts_add_to_cart < ts_view_item)
    + COUNTIF(ts_begin_checkout < ts_add_to_cart)
    + COUNTIF(ts_shipping < ts_begin_checkout)
    + COUNTIF(ts_payment < ts_shipping)
    + COUNTIF(ts_purchase < ts_payment)                    AS time_order_violations
FROM funnel_analytics.session_funnel;
