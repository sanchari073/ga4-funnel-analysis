-- 04f_label_summary.sql
-- Builds: nothing (diagnostic). Per channel_group: how often the event that
-- set the session's channel sits at the very start of the session, and the
-- median seconds from session start to that event.
-- Why: session_start never carries a medium, so a session's channel comes
-- from a later event. If that event is often well into the session, the
-- label may reflect something that happened mid-visit rather than how the
-- visit began. "At start" means the labeling event has the session's first
-- timestamp (0 seconds), so ties with session_start count as the start.
-- No conversion numbers here.

WITH labelled AS (
  SELECT
    channel_group,
    seconds_from_session_start,
    PERCENTILE_CONT(seconds_from_session_start, 0.5) OVER (PARTITION BY channel_group) AS median_s
  FROM funnel_analytics.sessions
  WHERE label_event_name IS NOT NULL
)
SELECT
  channel_group,
  COUNT(*)                                                         AS sessions,
  ROUND(100 * COUNTIF(seconds_from_session_start = 0) / COUNT(*), 2) AS pct_labeled_at_session_start,
  ROUND(ANY_VALUE(median_s), 1)                                    AS median_seconds_from_start
FROM labelled
GROUP BY channel_group
ORDER BY sessions DESC;
