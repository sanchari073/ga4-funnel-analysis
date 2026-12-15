-- 03d_cost_test_stg.sql
-- Builds: nothing (cost test). Sessions, sessions with a real medium, and
-- purchase sessions, read from stg_events.
-- Why: I want proof that querying staging is cheaper than the raw export.
-- 03d_cost_test_raw.sql asks the same question of the raw tables.

SELECT
  COUNT(DISTINCT session_key) AS sessions,
  COUNT(DISTINCT IF(param_medium IS NOT NULL
                    AND param_medium NOT IN ('', '<Other>', '(data deleted)'),
                    session_key, NULL)) AS sessions_with_real_medium,
  COUNT(DISTINCT IF(event_name = 'purchase', session_key, NULL)) AS purchase_sessions
FROM funnel_analytics.stg_events;
