-- 03_stg_events.sql
-- Builds: funnel_analytics.stg_events, one row per raw event with only the
-- columns I need and the event_params I use flattened into plain columns.
-- Why: every later stage reads this small table instead of rescanning the
-- nested raw export (up to 1.5 GB per query in Stage 1).
--
-- Choices I made:
-- * I keep ALL event types. Session channel coverage depends on events like
--   user_engagement and scroll, which carry medium far more often than
--   session_start (which never does).
-- * Source/medium/campaign stay as raw strings, placeholders included.
--   Mapping them to channels is Stage 3's job, not staging's.
-- * transaction_id stays raw too ('(not set)', NULL, '' included), so the
--   revenue rules are applied in one visible place later.
-- * Params are read with MAX() so a key that repeats inside one event can't
--   break the subquery.
-- * Not partitioned by event_date: this project runs in the BigQuery sandbox,
--   where partitions expire 60 days after their partition date. Every
--   2020-21 partition would be deleted on write. Clustering still lets
--   session- and event-level queries read less.

CREATE OR REPLACE TABLE funnel_analytics.stg_events
CLUSTER BY session_key, event_name
AS
WITH base AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date)          AS event_date,
    TIMESTAMP_MICROS(event_timestamp)         AS event_ts,
    event_name,
    user_pseudo_id,
    (SELECT MAX(p.value.int_value)    FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS ga_session_id,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'source')        AS param_source,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'medium')        AS param_medium,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'campaign')      AS param_campaign,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'page_location') AS page_location,
    traffic_source.source                     AS user_first_source,
    traffic_source.medium                     AS user_first_medium,
    device.category                           AS device_category,
    geo.country                               AS country,
    ecommerce.purchase_revenue_in_usd         AS purchase_revenue_usd,
    ecommerce.transaction_id                  AS transaction_id
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
)
SELECT
  event_date,
  event_ts,
  event_name,
  user_pseudo_id,
  ga_session_id,
  CONCAT(user_pseudo_id, '-', CAST(ga_session_id AS STRING)) AS session_key,
  param_source,
  param_medium,
  param_campaign,
  user_first_source,
  user_first_medium,
  device_category,
  country,
  page_location,
  purchase_revenue_usd,
  transaction_id
FROM base;
