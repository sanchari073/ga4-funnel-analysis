-- 00_connection_test.sql
-- Builds: nothing. A one-row sanity check of the public GA4 sample.
-- Why: I want to confirm auth, billing project and table access work, and
-- record the dataset's size (events, users, days) before modeling anything.
-- This is the sample query from Google's dataset docs, unchanged.

SELECT
  COUNT(*)                       AS event_count,
  COUNT(DISTINCT user_pseudo_id) AS user_count,
  COUNT(DISTINCT event_date)     AS day_count
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`;
