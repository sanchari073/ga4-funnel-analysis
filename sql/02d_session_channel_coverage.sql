-- 02d_session_channel_coverage.sql
-- Builds: nothing (discovery). One row of session-level coverage checks.
-- Why: 02a showed event-level medium sits on only a third of events and never
-- on session_start. Before Stage 3 picks a session channel, I need to know how
-- many SESSIONS have a usable medium on at least one event, whether medium
-- changes inside a session, how many sessions lack a session_start, and how
-- well purchase sessions in particular are covered.
-- A session is user_pseudo_id + ga_session_id. "Real" medium excludes the
-- placeholders <Other>, (data deleted), NULL and ''.

WITH ev AS (
  SELECT
    user_pseudo_id,
    (SELECT MAX(p.value.int_value) FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS ga_session_id,
    event_name,
    EXISTS (SELECT 1 FROM UNNEST(event_params) AS p WHERE p.key = 'medium') AS has_medium_key,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'medium') AS medium
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
),
sess AS (
  SELECT
    user_pseudo_id,
    ga_session_id,
    LOGICAL_OR(has_medium_key) AS any_medium,
    COUNT(DISTINCT IF(medium IS NOT NULL AND medium NOT IN ('', '<Other>', '(data deleted)'),
                      medium, NULL))       AS n_real_mediums,
    LOGICAL_OR(event_name = 'session_start') AS has_session_start,
    LOGICAL_OR(event_name = 'purchase')      AS has_purchase
  FROM ev
  GROUP BY user_pseudo_id, ga_session_id
)
SELECT
  COUNT(*)                                                          AS sessions,
  COUNTIF(n_real_mediums >= 1)                                      AS sessions_with_real_medium,
  ROUND(100 * COUNTIF(n_real_mediums >= 1) / COUNT(*), 2)           AS pct_sessions_with_real_medium,
  COUNTIF(any_medium)                                               AS sessions_with_any_medium,
  ROUND(100 * COUNTIF(any_medium) / COUNT(*), 2)                    AS pct_sessions_with_any_medium,
  COUNTIF(n_real_mediums >= 2)                                      AS sessions_2plus_real_mediums,
  ROUND(100 * COUNTIF(n_real_mediums >= 2) / COUNT(*), 2)           AS pct_of_all_sessions_2plus,
  ROUND(100 * COUNTIF(n_real_mediums >= 2)
        / NULLIF(COUNTIF(n_real_mediums >= 1), 0), 2)               AS pct_of_real_medium_sessions_2plus,
  COUNTIF(NOT has_session_start)                                    AS sessions_without_session_start,
  ROUND(100 * COUNTIF(NOT has_session_start) / COUNT(*), 2)         AS pct_sessions_without_session_start,
  COUNTIF(has_purchase)                                             AS purchase_sessions,
  COUNTIF(has_purchase AND n_real_mediums >= 1)                     AS purchase_sessions_with_real_medium,
  ROUND(100 * COUNTIF(has_purchase AND n_real_mediums >= 1)
        / NULLIF(COUNTIF(has_purchase), 0), 2)                      AS pct_purchase_sessions_with_real_medium
FROM sess;
