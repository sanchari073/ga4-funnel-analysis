-- 04_sessions.sql
-- Builds: funnel_analytics.sessions, one row per session_key, read from
-- stg_events only.
-- Why: every funnel, channel and device comparison I make is per session,
-- so I settle what a session's channel, device and revenue are once, here.
--
-- Choices I made:
-- * session_date is the event_date of the session's first event. event_date
--   is in the property's reporting time zone, so it stays inside the
--   dataset's Nov 1 to Jan 31 range; DATE(event_ts) would be UTC.
-- * device_category, country, user_first_medium and user_first_source come
--   from the session's first event. Ties on timestamp are broken by
--   event_name so the result is deterministic.
-- * session_medium is the first non-placeholder event-level medium by
--   timestamp. session_start never carries a medium, so I look across all
--   of the session's events. session_source, label_event_name and
--   seconds_from_session_start all come from that same labeling event, so I
--   can see which event set the channel and how late in the session it came.
-- * Channel groups (mapping fixed before looking at any conversion numbers):
--     organic -> Organic Search, cpc -> Paid Search, referral -> Referral,
--     (none) -> Direct (every (none) event has source (direct)),
--     affiliate -> Affiliate (all from source "Partners"),
--     email -> Email, any other real medium -> Other.
--   Referral whose source is the store's own domain
--   (shop.googlemerchandisestore.com or googlemerchandisestore.com) ->
--   "Self-referral". The store's own domain is not an outside referrer, so I
--   keep these sessions apart rather than crediting them to Referral.
--   Then any real group under 1,000 sessions merges into "Other". Today that
--   folds in Email (197 sessions); I don't analyze email as its own channel.
--   Sessions whose mediums are all placeholders -> "Obfuscated".
--   Sessions with no medium on any event -> "No session source".
--   The 1,000 floor never touches Self-referral, Obfuscated or No session
--   source: none of them is a channel I compare.
-- * acquisition_channel applies the same mapping to user_first_medium and
--   user_first_source (user-level first touch). I use it only as a
--   robustness check.
-- * Revenue: a transaction_id counts once per session (dedupe on
--   session_key + transaction_id). Copies inside one session all carry the
--   same revenue (checked in Stage 2), so MAX() picks that value. A purchase
--   with no usable id ('(not set)', NULL, '') counts as one transaction of
--   its own, and no_id_transactions flags how many a session has.
--   $0 purchases still count.

CREATE OR REPLACE TABLE funnel_analytics.sessions AS
WITH ev AS (
  SELECT
    *,
    param_medium IS NOT NULL
      AND param_medium NOT IN ('', '<Other>', '(data deleted)') AS is_real_medium
  FROM funnel_analytics.stg_events
),
channel_map AS (
  SELECT * FROM UNNEST([
    STRUCT('organic' AS medium, 'Organic Search' AS channel),
    ('cpc',       'Paid Search'),
    ('referral',  'Referral'),
    ('(none)',    'Direct'),
    ('affiliate', 'Affiliate'),
    ('email',     'Email')
  ])
),
sess AS (
  SELECT
    session_key,
    ANY_VALUE(user_pseudo_id)                                     AS user_pseudo_id,
    MIN(event_ts)                                                 AS session_start_ts,
    ARRAY_AGG(event_date ORDER BY event_ts, event_name LIMIT 1)[OFFSET(0)]        AS session_date,
    ARRAY_AGG(device_category ORDER BY event_ts, event_name LIMIT 1)[OFFSET(0)]   AS device_category,
    ARRAY_AGG(country ORDER BY event_ts, event_name LIMIT 1)[OFFSET(0)]           AS country,
    ARRAY_AGG(user_first_medium ORDER BY event_ts, event_name LIMIT 1)[OFFSET(0)] AS user_first_medium,
    ARRAY_AGG(user_first_source ORDER BY event_ts, event_name LIMIT 1)[OFFSET(0)] AS user_first_source,
    LOGICAL_OR(event_name = 'first_visit')                        AS is_new_user,
    -- The labeling event: the first event with a real medium. I keep its
    -- medium, source, name and timestamp together so they can't drift apart.
    ARRAY_AGG(IF(is_real_medium,
                 STRUCT(param_medium AS medium, param_source AS source,
                        event_name AS event_name, event_ts AS ts),
                 NULL)
              IGNORE NULLS ORDER BY event_ts, event_name, param_medium LIMIT 1
             )[SAFE_OFFSET(0)]                                    AS label,
    LOGICAL_OR(param_medium IS NOT NULL)                          AS has_any_medium,
    COUNTIF(event_name = 'purchase')                              AS purchase_events
  FROM ev
  GROUP BY session_key
),
purchases AS (
  SELECT
    session_key,
    IF(transaction_id IS NULL OR transaction_id IN ('', '(not set)'),
       NULL, transaction_id)  AS txn_id,
    purchase_revenue_usd
  FROM ev
  WHERE event_name = 'purchase'
),
txns AS (
  -- One row per (session, usable transaction_id)...
  SELECT session_key, txn_id, MAX(purchase_revenue_usd) AS revenue_usd
  FROM purchases
  WHERE txn_id IS NOT NULL
  GROUP BY session_key, txn_id
  UNION ALL
  -- ...plus one row per purchase that has no usable id.
  SELECT session_key, NULL AS txn_id, purchase_revenue_usd AS revenue_usd
  FROM purchases
  WHERE txn_id IS NULL
),
sess_txn AS (
  SELECT
    session_key,
    COUNT(*)                AS transactions,
    COUNTIF(txn_id IS NULL) AS no_id_transactions,
    SUM(revenue_usd)        AS revenue_usd
  FROM txns
  GROUP BY session_key
),
labelled AS (
  SELECT
    s.* EXCEPT (label),
    s.label.medium     AS session_medium,
    s.label.source     AS session_source,
    s.label.event_name AS label_event_name,
    TIMESTAMP_DIFF(s.label.ts, s.session_start_ts, MICROSECOND) / 1e6 AS seconds_from_session_start,
    CASE
      WHEN s.label.medium = 'referral'
        AND s.label.source IN ('shop.googlemerchandisestore.com', 'googlemerchandisestore.com')
        THEN 'Self-referral'
      WHEN s.label.medium IS NOT NULL THEN COALESCE(m.channel, 'Other')
      WHEN s.has_any_medium THEN 'Obfuscated'
      ELSE 'No session source'
    END AS channel_candidate,
    CASE
      WHEN s.user_first_medium IS NULL OR s.user_first_medium = '' THEN 'No first-touch source'
      WHEN s.user_first_medium IN ('<Other>', '(data deleted)') THEN 'Obfuscated'
      WHEN s.user_first_medium = 'referral'
        AND s.user_first_source IN ('shop.googlemerchandisestore.com', 'googlemerchandisestore.com')
        THEN 'Self-referral'
      ELSE COALESCE(a.channel, 'Other')
    END AS acquisition_candidate
  FROM sess AS s
  LEFT JOIN channel_map AS m ON s.label.medium = m.medium
  LEFT JOIN channel_map AS a ON s.user_first_medium = a.medium
),
sized AS (
  SELECT
    *,
    COUNT(*) OVER (PARTITION BY channel_candidate)     AS channel_candidate_sessions,
    COUNT(*) OVER (PARTITION BY acquisition_candidate) AS acquisition_candidate_sessions
  FROM labelled
)
SELECT
  z.session_key,
  z.user_pseudo_id,
  z.session_start_ts,
  z.session_date,
  z.device_category,
  z.country,
  z.is_new_user,
  z.session_medium,
  z.session_source,
  z.label_event_name,
  z.seconds_from_session_start,
  -- The 1,000-session floor applies only to channels I compare.
  IF(z.channel_candidate NOT IN ('Self-referral', 'Obfuscated', 'No session source')
       AND z.channel_candidate_sessions < 1000,
     'Other', z.channel_candidate)                                  AS channel_group,
  z.user_first_medium,
  z.user_first_source,
  IF(z.acquisition_candidate NOT IN ('Self-referral', 'Obfuscated', 'No first-touch source')
       AND z.acquisition_candidate_sessions < 1000,
     'Other', z.acquisition_candidate)                              AS acquisition_channel,
  z.purchase_events > 0                                             AS has_purchase,
  z.purchase_events,
  COALESCE(t.transactions, 0)                                       AS transactions,
  COALESCE(t.no_id_transactions, 0)                                 AS no_id_transactions,
  COALESCE(t.revenue_usd, 0)                                        AS revenue_usd
FROM sized AS z
LEFT JOIN sess_txn AS t USING (session_key);
