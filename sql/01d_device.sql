-- 01d_device.sql
-- Builds: nothing (profile). Distribution of device.category.
-- Why: business question 3 compares desktop / mobile / tablet, so I need
-- to know which categories exist and how many events have a placeholder.

SELECT
  CASE
    WHEN device.category IS NULL THEN 'NULL'
    WHEN device.category = '' THEN "'' (empty)"
    ELSE device.category
  END AS device_category,
  IF(device.category IS NULL OR device.category IN ('', '<Other>', '(data deleted)'),
     'placeholder', 'real')                         AS value_kind,
  COUNT(*)                                          AS events,
  ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 2)  AS pct_events,
  COUNT(DISTINCT user_pseudo_id)                    AS users
FROM `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*`
WHERE _TABLE_SUFFIX BETWEEN '20201101' AND '20210131'
GROUP BY device_category, value_kind
ORDER BY events DESC;
