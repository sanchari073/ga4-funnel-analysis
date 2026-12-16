-- 09c_channel_step_funnel.sql
-- Builds: nothing (read for Stage 6). Open-funnel sessions per
-- channel_group x step, summed over devices from agg_funnel_by_channel.
-- Why: the whole-site funnel chart and the channel x step heatmap both start
-- from these counts. I sum over devices here and compute every step
-- conversion in the notebook, so the site, baseline and channel rates all
-- come from the same counts.

SELECT
  channel_group,
  outside_baseline,
  step_order,
  step,
  SUM(sessions) AS sessions
FROM funnel_analytics.agg_funnel_by_channel
GROUP BY channel_group, outside_baseline, step_order, step
ORDER BY channel_group, step_order;
