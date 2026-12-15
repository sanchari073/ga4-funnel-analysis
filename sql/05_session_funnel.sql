-- 05_session_funnel.sql
-- Builds: funnel_analytics.session_funnel, one row per session with open
-- and closed (ordered) funnel flags, read from stg_events and sessions only.
-- Why: every funnel number I report comes from these flags, so I compute
-- both definitions once, side by side, from the same events.
--
-- Choices I made:
-- * The top of the funnel is every session in `sessions`, not session_start
--   (5,272 sessions have none). A session with no funnel events keeps all
--   flags FALSE rather than dropping out.
-- * Open flag: the session has at least one event of that step.
-- * Closed flag: each step has a qualifying time, the earliest event of that
--   step at or after the previous step's qualifying time. view_item's
--   qualifying time is simply its earliest event. A step is closed when its
--   qualifying time exists. I use >= because GA4 events often share a
--   timestamp, and a strict > would drop real sequences.
-- * I keep each step's qualifying time (ts_*) so I can count ties and
--   measure time between steps later.
-- * channel_group, acquisition_channel, device_category and session_date
--   come from `sessions` so every breakdown uses the same labels.

CREATE OR REPLACE TABLE funnel_analytics.session_funnel AS
WITH step_times AS (
  -- Every timestamp of each step, per session.
  SELECT
    session_key,
    ARRAY_AGG(IF(event_name = 'view_item',         event_ts, NULL) IGNORE NULLS) AS t_view_item,
    ARRAY_AGG(IF(event_name = 'add_to_cart',       event_ts, NULL) IGNORE NULLS) AS t_add_to_cart,
    ARRAY_AGG(IF(event_name = 'begin_checkout',    event_ts, NULL) IGNORE NULLS) AS t_begin_checkout,
    ARRAY_AGG(IF(event_name = 'add_shipping_info', event_ts, NULL) IGNORE NULLS) AS t_shipping,
    ARRAY_AGG(IF(event_name = 'add_payment_info',  event_ts, NULL) IGNORE NULLS) AS t_payment,
    ARRAY_AGG(IF(event_name = 'purchase',          event_ts, NULL) IGNORE NULLS) AS t_purchase
  FROM funnel_analytics.stg_events
  WHERE event_name IN ('view_item', 'add_to_cart', 'begin_checkout',
                       'add_shipping_info', 'add_payment_info', 'purchase')
  GROUP BY session_key
),
base AS (
  SELECT
    s.session_key,
    s.channel_group,
    s.acquisition_channel,
    s.device_category,
    s.session_date,
    COALESCE(t.t_view_item, [])      AS t_view_item,
    COALESCE(t.t_add_to_cart, [])    AS t_add_to_cart,
    COALESCE(t.t_begin_checkout, []) AS t_begin_checkout,
    COALESCE(t.t_shipping, [])       AS t_shipping,
    COALESCE(t.t_payment, [])        AS t_payment,
    COALESCE(t.t_purchase, [])       AS t_purchase
  FROM funnel_analytics.sessions AS s
  LEFT JOIN step_times AS t USING (session_key)
),
-- Qualifying times, one step at a time. A NULL previous time makes the
-- comparison NULL, so the chain stops there.
q1 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_view_item) AS x) AS ts_view_item FROM base
),
q2 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_add_to_cart) AS x WHERE x >= ts_view_item) AS ts_add_to_cart FROM q1
),
q3 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_begin_checkout) AS x WHERE x >= ts_add_to_cart) AS ts_begin_checkout FROM q2
),
q4 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_shipping) AS x WHERE x >= ts_begin_checkout) AS ts_shipping FROM q3
),
q5 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_payment) AS x WHERE x >= ts_shipping) AS ts_payment FROM q4
),
q6 AS (
  SELECT *, (SELECT MIN(x) FROM UNNEST(t_purchase) AS x WHERE x >= ts_payment) AS ts_purchase FROM q5
)
SELECT
  session_key,
  channel_group,
  acquisition_channel,
  device_category,
  session_date,
  -- Open funnel: did the step at all.
  ARRAY_LENGTH(t_view_item) > 0      AS has_view_item,
  ARRAY_LENGTH(t_add_to_cart) > 0    AS has_add_to_cart,
  ARRAY_LENGTH(t_begin_checkout) > 0 AS has_begin_checkout,
  ARRAY_LENGTH(t_shipping) > 0       AS has_shipping,
  ARRAY_LENGTH(t_payment) > 0        AS has_payment,
  ARRAY_LENGTH(t_purchase) > 0       AS has_purchase,
  -- Closed funnel: did the step in order.
  ts_view_item IS NOT NULL           AS closed_view_item,
  ts_add_to_cart IS NOT NULL         AS closed_add_to_cart,
  ts_begin_checkout IS NOT NULL      AS closed_begin_checkout,
  ts_shipping IS NOT NULL            AS closed_shipping,
  ts_payment IS NOT NULL             AS closed_payment,
  ts_purchase IS NOT NULL            AS closed_purchase,
  ts_view_item,
  ts_add_to_cart,
  ts_begin_checkout,
  ts_shipping,
  ts_payment,
  ts_purchase
FROM q6;
