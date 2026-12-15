-- 04a_medium_source.sql
-- Builds: nothing (discovery). Event-level medium x source pairs from
-- stg_events: the top 5 sources within each medium.
-- Why: before I map mediums to channels I want to see what sits behind each
-- one. In particular, (none) should pair with (direct) before I call it
-- Direct, and I want to know what the affiliate and cpc sources look like.

WITH pairs AS (
  SELECT
    COALESCE(param_medium, 'NULL') AS medium,
    COALESCE(param_source, 'NULL') AS source,
    COUNT(*)                       AS events,
    COUNT(DISTINCT session_key)    AS sessions
  FROM funnel_analytics.stg_events
  WHERE param_medium IS NOT NULL OR param_source IS NOT NULL
  GROUP BY medium, source
)
SELECT
  medium,
  source,
  events,
  ROUND(100 * events / SUM(events) OVER (PARTITION BY medium), 2) AS pct_of_medium_events,
  sessions,
  SUM(events) OVER (PARTITION BY medium)                          AS medium_events,
  COUNT(*) OVER (PARTITION BY medium)                             AS sources_for_medium
FROM pairs
QUALIFY ROW_NUMBER() OVER (PARTITION BY medium ORDER BY events DESC) <= 5
ORDER BY medium_events DESC, events DESC;
