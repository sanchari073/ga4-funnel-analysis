-- 03b_duplicate_events.sql
-- Builds: nothing (check). Exact duplicate events in the raw export: same
-- user, session, event_name, timestamp and full event_params.
-- Why: duplicates would inflate step counts. I only report them here; I don't
-- drop anything. This one reads the raw tables because stg_events doesn't keep
-- the full params, and "exact" has to mean all of them.

WITH e AS (
  SELECT
    user_pseudo_id,
    (SELECT MAX(p.value.int_value) FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS ga_session_id,
    event_name,
    event_timestamp,
    TO_JSON_STRING(event_params) AS params_json
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
),
dup_groups AS (
  SELECT COUNT(*) AS n
  FROM e
  GROUP BY user_pseudo_id, ga_session_id, event_name, event_timestamp, params_json
)
SELECT
  SUM(n)                                          AS events,
  COUNTIF(n > 1)                                  AS duplicate_groups,
  SUM(IF(n > 1, n, 0))                            AS events_in_duplicate_groups,
  SUM(n - 1)                                      AS extra_copies,
  ROUND(100 * SUM(n - 1) / SUM(n), 4)             AS pct_extra_copies
FROM dup_groups;
