-- 10_item_category.sql
-- Builds: nothing (lookup for the dashboard). One item_category per item_name.
-- Why: an item carries many categories in this data, because a view_item row
-- takes the category of the page its list was on (Home/Apparel/, Home/Shop
-- by Brand/ and so on). agg_products keeps item_name and item_category as
-- separate levels for that reason. The dashboard's product filter needs one
-- category per item, so I take the category the item was most often bought
-- under; for an item never bought, the one it most often appeared under.
-- A placeholder category ('(not set)', '<Other>', '', NULL) wins only if the
-- item has nothing else. Ties go to the alphabetically first category.
-- item_name is COALESCEd to 'NULL' the same way agg_products does, so the
-- two join on it.

WITH r AS (
  SELECT
    COALESCE(item_name, 'NULL')                                            AS item_name,
    item_category,
    event_name = 'purchase'                                                AS is_purchase,
    item_category IS NULL OR item_category IN ('', '(not set)', '<Other>') AS category_placeholder
  FROM funnel_analytics.stg_items
  WHERE item_index IS NOT NULL
),
c AS (
  SELECT
    item_name,
    item_category,
    category_placeholder,
    COUNTIF(is_purchase) AS purchase_rows,
    COUNT(*)             AS all_rows
  FROM r
  GROUP BY item_name, item_category, category_placeholder
)
SELECT
  item_name,
  item_category,
  purchase_rows,
  all_rows
FROM c
QUALIFY ROW_NUMBER() OVER (
  PARTITION BY item_name
  ORDER BY category_placeholder, purchase_rows DESC, all_rows DESC, item_category
) = 1
ORDER BY item_name;
