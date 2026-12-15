-- 04g_label_events.sql
-- Builds: nothing (diagnostic). Per channel_group, the top 5 event names
-- that set the session's channel, with their share of the group.
-- Why: if one channel is mostly labeled by, say, begin_checkout while
-- another is labeled by page_view, the channels aren't being assigned on
-- equal terms, and I want to know that before comparing them.

WITH counts AS (
  SELECT channel_group, label_event_name, COUNT(*) AS sessions
  FROM funnel_analytics.sessions
  WHERE label_event_name IS NOT NULL
  GROUP BY channel_group, label_event_name
)
SELECT
  channel_group,
  label_event_name,
  sessions,
  ROUND(100 * sessions / SUM(sessions) OVER (PARTITION BY channel_group), 2) AS pct_of_channel,
  ROW_NUMBER() OVER (PARTITION BY channel_group ORDER BY sessions DESC, label_event_name) AS rank_in_channel
FROM counts
QUALIFY rank_in_channel <= 5
ORDER BY SUM(sessions) OVER (PARTITION BY channel_group) DESC, channel_group, rank_in_channel;
