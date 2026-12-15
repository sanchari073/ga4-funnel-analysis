-- 03a_stg_checks.sql
-- Builds: nothing (check). One row of row/session/user counts from stg_events.
-- Why: staging must lose nothing. Every number here has a known value from
-- Stage 0/1 on the raw tables, and the notebook asserts each one matches.

SELECT
  COUNT(*)                                                        AS row_count,
  COUNT(DISTINCT session_key)                                     AS distinct_sessions,
  COUNT(DISTINCT user_pseudo_id)                                  AS distinct_users,
  ROUND(100 * COUNTIF(ga_session_id IS NULL) / COUNT(*), 4)       AS pct_null_session_id,
  COUNT(DISTINCT IF(param_medium IS NOT NULL
                    AND param_medium NOT IN ('', '<Other>', '(data deleted)'),
                    session_key, NULL))                           AS sessions_with_real_medium
FROM funnel_analytics.stg_events;
