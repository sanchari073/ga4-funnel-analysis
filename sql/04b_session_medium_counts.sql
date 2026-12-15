-- 04b_session_medium_counts.sql
-- Builds: nothing (discovery). Sessions by their first real event-level
-- medium, plus the two kinds of session without one.
-- Why: small mediums (affiliate, email) need a session count before I decide
-- whether they can stand as their own channel. My rule: any channel group
-- under 1,000 sessions merges into "Other". This uses the same first-real-
-- medium logic as 04_sessions.sql.

WITH s AS (
  SELECT
    session_key,
    ARRAY_AGG(
      IF(param_medium NOT IN ('', '<Other>', '(data deleted)'), param_medium, NULL)
      IGNORE NULLS ORDER BY event_ts, event_name, param_medium LIMIT 1
    )[SAFE_OFFSET(0)]                    AS session_medium,
    LOGICAL_OR(param_medium IS NOT NULL) AS any_medium
  FROM funnel_analytics.stg_events
  GROUP BY session_key
)
SELECT
  CASE
    WHEN session_medium IS NOT NULL THEN session_medium
    WHEN any_medium THEN '(placeholder mediums only)'
    ELSE '(no medium on any event)'
  END                                               AS first_real_medium,
  COUNT(*)                                          AS sessions,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_sessions
FROM s
GROUP BY first_real_medium
ORDER BY sessions DESC;
