-- 01a_date_coverage.sql
-- Builds: nothing (profile). One row per calendar day from 2020-11-01 to
-- 2021-01-31 (widened if the data runs outside that), with its event count.
-- Why: I need to confirm the date range and that no day is missing before
-- I trend anything by week. A missing day would show up here with 0 events.
-- I deliberately skip the _TABLE_SUFFIX filter here: this query is what
-- tells me the real range, so I don't want to assume it.

WITH daily AS (
  SELECT
    PARSE_DATE('%Y%m%d', event_date) AS event_date,
    COUNT(*)                         AS events
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  GROUP BY 1
),
calendar AS (
  SELECT d AS event_date
  FROM UNNEST(GENERATE_DATE_ARRAY(
    LEAST(DATE '2020-11-01', (SELECT MIN(event_date) FROM daily)),
    GREATEST(DATE '2021-01-31', (SELECT MAX(event_date) FROM daily))
  )) AS d
)
SELECT
  c.event_date,
  COALESCE(d.events, 0) AS events
FROM calendar AS c
LEFT JOIN daily AS d
  ON c.event_date = d.event_date
ORDER BY c.event_date;
