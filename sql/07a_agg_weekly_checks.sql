-- 07a_agg_weekly_checks.sql
-- Builds: nothing (check). Weekly totals next to the sessions table, plus
-- the flag and coverage facts I rely on.
-- Why: the weekly table must add back up to every session, purchase and
-- dollar, and each holiday flag must mark exactly one week.

SELECT
  (SELECT SUM(sessions) FROM funnel_analytics.agg_weekly)                        AS weekly_sessions,
  (SELECT SUM(purchase_sessions) FROM funnel_analytics.agg_weekly)               AS weekly_purchase_sessions,
  (SELECT SUM(transactions) FROM funnel_analytics.agg_weekly)                    AS weekly_transactions,
  (SELECT ROUND(SUM(revenue_usd), 2) FROM funnel_analytics.agg_weekly)           AS weekly_revenue_usd,
  (SELECT COUNT(*) FROM funnel_analytics.sessions)                               AS sessions,
  (SELECT COUNTIF(has_purchase) FROM funnel_analytics.sessions)                  AS purchase_sessions,
  (SELECT SUM(transactions) FROM funnel_analytics.sessions)                      AS transactions,
  (SELECT ROUND(SUM(revenue_usd), 2) FROM funnel_analytics.sessions)             AS revenue_usd,
  (SELECT COUNT(DISTINCT week_start) FROM funnel_analytics.agg_weekly)           AS weeks,
  (SELECT SUM(d) FROM (SELECT DISTINCT week_start, days_in_week_covered AS d FROM funnel_analytics.agg_weekly)) AS days_covered,
  (SELECT COUNT(DISTINCT IF(black_friday_week, week_start, NULL)) FROM funnel_analytics.agg_weekly) AS black_friday_weeks,
  (SELECT COUNT(DISTINCT IF(cyber_monday_week, week_start, NULL)) FROM funnel_analytics.agg_weekly) AS cyber_monday_weeks,
  (SELECT COUNT(DISTINCT IF(christmas_week, week_start, NULL)) FROM funnel_analytics.agg_weekly)    AS christmas_weeks,
  (SELECT STRING_AGG(DISTINCT channel_group, ', ' ORDER BY channel_group)
     FROM funnel_analytics.agg_weekly WHERE outside_baseline)                   AS outside_baseline_groups,
  (SELECT COUNT(*) FROM funnel_analytics.agg_weekly)                             AS agg_rows;
