-- 06_agg_funnel_channel.sql
-- Builds: funnel_analytics.agg_funnel_by_channel, one row per
-- channel_group x device_category x funnel step (open funnel, my headline).
-- Why: this is the table behind the channel and device comparisons and the
-- dashboard's funnel pages, so it has to be small, complete and self-describing.
--
-- Choices I made:
-- * Every channel_group stays as its own row, including the four outside
--   my baseline (Self-referral, Obfuscated, No session source, Other), flagged
--   by outside_baseline so I can filter them out of comparisons without losing
--   them. Other is all email (197 sessions), and I don't analyze email as a
--   channel; I first left it in the baseline and corrected that in Stage 6.
-- * Step 0 is every session in the segment, so overall_conversion is
--   sessions at the step / all sessions in the segment.
-- * Rates are stored as unrounded fractions (0 to 1); I format them where
--   I show them.
-- * segment_* columns describe the whole channel x device segment and repeat
--   on each of its step rows. I never sum them across steps.
-- * AOV = revenue / transactions, using the per-session transaction dedupe
--   from the sessions table.

CREATE OR REPLACE TABLE funnel_analytics.agg_funnel_by_channel AS
WITH seg AS (
  SELECT
    s.channel_group,
    s.device_category,
    COUNT(*)                     AS segment_sessions,
    COUNTIF(f.has_view_item)      AS s1,
    COUNTIF(f.has_add_to_cart)    AS s2,
    COUNTIF(f.has_begin_checkout) AS s3,
    COUNTIF(f.has_shipping)       AS s4,
    COUNTIF(f.has_payment)        AS s5,
    COUNTIF(f.has_purchase)       AS s6,
    SUM(s.transactions)           AS segment_transactions,
    SUM(s.revenue_usd)            AS segment_revenue_usd
  FROM funnel_analytics.sessions AS s
  JOIN funnel_analytics.session_funnel AS f USING (session_key)
  GROUP BY s.channel_group, s.device_category
),
long AS (
  SELECT seg.*, st.step_order, st.step, st.sessions
  FROM seg,
  UNNEST([
    STRUCT(0 AS step_order, 'session' AS step, segment_sessions AS sessions),
    (1, 'view_item', s1), (2, 'add_to_cart', s2), (3, 'begin_checkout', s3),
    (4, 'add_shipping_info', s4), (5, 'add_payment_info', s5), (6, 'purchase', s6)
  ]) AS st
)
SELECT
  channel_group,
  channel_group IN ('Self-referral', 'Obfuscated', 'No session source', 'Other') AS outside_baseline,
  device_category,
  step_order,
  step,
  sessions,
  SAFE_DIVIDE(sessions, LAG(sessions) OVER (
    PARTITION BY channel_group, device_category ORDER BY step_order))   AS step_conversion,
  SAFE_DIVIDE(sessions, segment_sessions)                               AS overall_conversion,
  segment_sessions,
  s6                                                                    AS segment_purchase_sessions,
  segment_transactions,
  segment_revenue_usd,
  SAFE_DIVIDE(segment_revenue_usd, segment_sessions)                    AS revenue_per_session,
  SAFE_DIVIDE(segment_revenue_usd, segment_transactions)                AS aov_usd
FROM long;
