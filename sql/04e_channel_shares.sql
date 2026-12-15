-- 04e_channel_shares.sql
-- Builds: nothing (report). Share of sessions in each channel_group and in
-- each acquisition_channel. No conversion numbers here; those come later.
-- Why: before comparing channels I want to state plainly how much traffic
-- sits outside the channels I compare. Self-referral, Obfuscated and the
-- no-source groups are reported as rows but kept out of the baseline;
-- pct_of_baseline is each compared channel's share of the baseline sessions.

WITH long AS (
  SELECT 'channel_group' AS field, channel_group AS channel FROM funnel_analytics.sessions
  UNION ALL
  SELECT 'acquisition_channel' AS field, acquisition_channel AS channel FROM funnel_analytics.sessions
),
flagged AS (
  SELECT
    field,
    channel,
    channel IN ('Self-referral', 'Obfuscated', 'No session source', 'No first-touch source') AS outside_baseline
  FROM long
)
SELECT
  field,
  channel,
  outside_baseline,
  COUNT(*)                                                          AS sessions,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (PARTITION BY field), 2) AS pct_sessions,
  IF(outside_baseline, NULL,
     ROUND(100 * COUNT(*) / SUM(IF(outside_baseline, 0, COUNT(*))) OVER (PARTITION BY field), 2)) AS pct_of_baseline
FROM flagged
GROUP BY field, channel, outside_baseline
ORDER BY field DESC, outside_baseline, sessions DESC;
