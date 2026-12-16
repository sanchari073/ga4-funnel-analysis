-- 09b_revenue_sessions.sql
-- Builds: nothing (read for Stage 6). One row per session with revenue
-- above $0, with both channel labels.
-- Why: the revenue-per-session bootstrap resamples sessions, but every other
-- session holds $0. I download only the sessions that carry revenue and fill
-- in each channel's zeros from its session count (09a), which gives exactly
-- the same per-session vector as downloading all 360,129 rows.

SELECT
  session_key,
  channel_group,
  acquisition_channel,
  revenue_usd
FROM funnel_analytics.sessions
WHERE revenue_usd > 0
ORDER BY session_key;
