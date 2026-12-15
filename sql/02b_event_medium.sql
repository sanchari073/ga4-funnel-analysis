-- 02b_event_medium.sql
-- Builds: nothing (discovery). Values of the event-level 'medium' param,
-- among events that carry the key, with placeholders labelled.
-- Why: if event-level medium exists and is mostly real, I can assign a
-- channel per session instead of falling back to user-level first-touch.
-- I use MAX() over the param so a duplicated key can't break the subquery.

WITH m AS (
  SELECT
    (SELECT MAX(p.value.string_value) FROM UNNEST(event_params) AS p WHERE p.key = 'medium') AS raw_value
  FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
  WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
    AND EXISTS (SELECT 1 FROM UNNEST(event_params) AS p WHERE p.key = 'medium')
)
SELECT
  CASE
    WHEN raw_value IS NULL THEN 'NULL'
    WHEN raw_value = '' THEN "'' (empty)"
    ELSE raw_value
  END AS value,
  IF(raw_value IS NULL OR raw_value IN ('', '<Other>', '(data deleted)'),
     'placeholder', 'real')                         AS value_kind,
  COUNT(*)                                          AS events,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_events
FROM m
GROUP BY value, value_kind
ORDER BY value_kind DESC, events DESC;
