-- 07b_weekly_total.sql
-- Builds: nothing (report). The weekly table with all channels combined.
-- Why: the site-wide holiday pattern first, before any channel split.

SELECT
  week_start,
  iso_week,
  ANY_VALUE(days_in_week_covered)                         AS days_in_week_covered,
  SUM(sessions)                                           AS sessions,
  SUM(purchase_sessions)                                  AS purchase_sessions,
  ROUND(100 * SUM(purchase_sessions) / SUM(sessions), 2)  AS conversion_pct,
  SUM(transactions)                                       AS transactions,
  ROUND(SUM(revenue_usd), 2)                              AS revenue_usd,
  ROUND(SUM(revenue_usd) / SUM(transactions), 2)         AS aov_usd,
  LOGICAL_OR(black_friday_week)                           AS black_friday_week,
  LOGICAL_OR(cyber_monday_week)                           AS cyber_monday_week,
  LOGICAL_OR(christmas_week)                              AS christmas_week
FROM funnel_analytics.agg_weekly
GROUP BY week_start, iso_week
ORDER BY week_start;
