-- 06a_agg_funnel_checks.sql
-- Builds: nothing (check). Totals from agg_funnel_by_channel next to the
-- same totals from the sessions table.
-- Why: the aggregate must not gain or lose sessions, purchases, transactions
-- or revenue. I read segment totals from step 0 only, so the repeated
-- segment_* columns are counted once per segment. I also list the groups
-- flagged outside_baseline, so a wrong flag shows up here.

SELECT
  (SELECT SUM(sessions) FROM funnel_analytics.agg_funnel_by_channel WHERE step_order = 0)                 AS agg_sessions,
  (SELECT SUM(sessions) FROM funnel_analytics.agg_funnel_by_channel WHERE step = 'purchase')              AS agg_purchase_sessions,
  (SELECT SUM(segment_transactions) FROM funnel_analytics.agg_funnel_by_channel WHERE step_order = 0)     AS agg_transactions,
  (SELECT ROUND(SUM(segment_revenue_usd), 2) FROM funnel_analytics.agg_funnel_by_channel WHERE step_order = 0) AS agg_revenue_usd,
  (SELECT COUNT(*) FROM funnel_analytics.sessions)                                                       AS sessions,
  (SELECT COUNTIF(has_purchase) FROM funnel_analytics.sessions)                                          AS purchase_sessions,
  (SELECT SUM(transactions) FROM funnel_analytics.sessions)                                              AS transactions,
  (SELECT ROUND(SUM(revenue_usd), 2) FROM funnel_analytics.sessions)                                     AS revenue_usd,
  (SELECT STRING_AGG(DISTINCT channel_group, ', ' ORDER BY channel_group)
     FROM funnel_analytics.agg_funnel_by_channel WHERE outside_baseline)                                 AS outside_baseline_groups,
  (SELECT COUNT(*) FROM funnel_analytics.agg_funnel_by_channel)                                          AS agg_rows;
