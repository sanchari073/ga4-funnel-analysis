-- 02c_null_session.sql
-- Builds: nothing (discovery). One row: how many events lack a usable
-- ga_session_id.
-- Why: my session key is user_pseudo_id + ga_session_id, so any event with
-- a NULL session id can't be placed in a session. I split "key missing"
-- from "key present but no integer value" in case the id is stored as a string.

WITH s AS (
  SELECT
    EXISTS (SELECT 1 FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS has_key,
    (SELECT MAX(p.value.int_value)    FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS sid_int,
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'ga_session_id') AS sid_str
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
)
SELECT
  COUNT(*)                                      AS events,
  COUNTIF(NOT has_key)                          AS events_without_key,
  COUNTIF(has_key AND sid_int IS NULL)          AS events_key_but_no_int,
  COUNTIF(sid_str IS NOT NULL)                  AS events_with_string_id,
  COUNTIF(sid_int IS NULL)                      AS events_null_session_id,
  ROUND(100 * COUNTIF(sid_int IS NULL) / COUNT(*), 4) AS pct_null_session_id
FROM s;
