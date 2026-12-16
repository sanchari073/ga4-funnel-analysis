-- 07_agg_weekly.sql
-- Builds: funnel_analytics.agg_weekly, one row per ISO week (Monday start)
-- x channel_group: sessions, purchase sessions, conversion rate, transactions
-- and revenue.
-- Why: this answers how the holiday season changed behavior, and feeds the
-- dashboard's trend page.
--
-- Choices I made:
-- * A session belongs to the week of its session_date (the first event's
--   reporting date).
-- * days_in_week_covered counts the dataset days that fall in the week, so a
--   partial week isn't read as a slump: Nov 1 2020 is a Sunday, so the first
--   week has one day.
-- * Holiday flags mark the week that contains each date. Black Friday
--   (Nov 27) and Cyber Monday (Nov 30) land in different ISO weeks.
-- * Every channel_group stays as its own row, flagged by outside_baseline,
--   with the same four groups as agg_funnel_by_channel.
-- * conversion_rate is purchase sessions / sessions, an unrounded fraction.

CREATE OR REPLACE TABLE funnel_analytics.agg_weekly AS
WITH s AS (
  SELECT
    DATE_TRUNC(session_date, ISOWEEK) AS week_start,
    session_date,
    channel_group,
    has_purchase,
    transactions,
    revenue_usd
  FROM funnel_analytics.sessions
),
week_days AS (
  SELECT week_start, COUNT(DISTINCT session_date) AS days_in_week_covered
  FROM s
  GROUP BY week_start
)
SELECT
  s.week_start,
  EXTRACT(ISOYEAR FROM s.week_start)                                AS iso_year,
  EXTRACT(ISOWEEK FROM s.week_start)                                AS iso_week,
  w.days_in_week_covered,
  s.channel_group,
  s.channel_group IN ('Self-referral', 'Obfuscated', 'No session source', 'Other') AS outside_baseline,
  COUNT(*)                                                          AS sessions,
  COUNTIF(s.has_purchase)                                           AS purchase_sessions,
  SAFE_DIVIDE(COUNTIF(s.has_purchase), COUNT(*))                    AS conversion_rate,
  SUM(s.transactions)                                               AS transactions,
  SUM(s.revenue_usd)                                                AS revenue_usd,
  s.week_start = DATE_TRUNC(DATE '2020-11-27', ISOWEEK)             AS black_friday_week,
  s.week_start = DATE_TRUNC(DATE '2020-11-30', ISOWEEK)             AS cyber_monday_week,
  s.week_start = DATE_TRUNC(DATE '2020-12-25', ISOWEEK)             AS christmas_week
FROM s
JOIN week_days AS w USING (week_start)
GROUP BY s.week_start, w.days_in_week_covered, s.channel_group;
