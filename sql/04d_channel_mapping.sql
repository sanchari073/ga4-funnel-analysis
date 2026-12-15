-- 04d_channel_mapping.sql
-- Builds: nothing (report). The final medium -> channel mapping as applied,
-- with the sessions behind each line.
-- Why: I want the mapping visible as data, including which values were
-- folded into "Other" by the 1,000-session floor and which referrals came
-- from the store's own domain, not only as a CASE in SQL.

SELECT
  'channel_group (event-level medium)' AS field,
  CASE
    WHEN channel_group = 'Self-referral' THEN CONCAT('referral from ', session_source)
    WHEN session_medium IS NOT NULL THEN session_medium
    WHEN channel_group = 'Obfuscated' THEN '(placeholder mediums only)'
    ELSE '(no medium on any event)'
  END                                  AS medium_value,
  channel_group                        AS channel,
  COUNT(*)                             AS sessions
FROM funnel_analytics.sessions
GROUP BY field, medium_value, channel
UNION ALL
SELECT
  'acquisition_channel (user first-touch medium)' AS field,
  IF(acquisition_channel = 'Self-referral',
     CONCAT('referral from ', user_first_source),
     COALESCE(user_first_medium, 'NULL'))         AS medium_value,
  acquisition_channel                             AS channel,
  COUNT(*)                                        AS sessions
FROM funnel_analytics.sessions
GROUP BY field, medium_value, channel
ORDER BY field DESC, sessions DESC;
