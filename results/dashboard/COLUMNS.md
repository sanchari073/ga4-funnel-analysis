# Dashboard data: columns

These files feed a Looker Studio dashboard through Google Sheets. They are written by the "Dashboard data" section of
`notebooks/ga4_funnel_analysis.ipynb`. Every file except `dash_opportunity.csv` holds counts and dollar sums, not
rates: I compute each rate in the dashboard as a ratio of sums (for example `SUM(purchase_sessions) / SUM(sessions)`)
so it stays correct under any filter. Averaging a precomputed rate across rows would weight small groups like large ones.

Shared columns:

- `channel_group`: session channel (Stage 3 mapping).
- `outside_baseline`: TRUE for Self-referral, Obfuscated, No session source and Other (all email). I describe these
  groups but never test them; the 5 tested channels are the rest.
- `device_category`: desktop, mobile or tablet.
- Revenue is in USD and follows my transaction rule: a usable transaction_id once per session, each purchase with no
  usable id on its own.

## dash_channel_device.csv

One row per channel_group x device_category.

| column | meaning |
|---|---|
| channel_group, outside_baseline, device_category | see above |
| sessions | sessions in the segment |
| purchase_sessions | sessions with at least one purchase event |
| transactions | transactions (rule above) |
| revenue_usd | purchase revenue |

## dash_funnel_steps.csv

Open funnel: a session counts at a step if it fired that event at all, in any order. One row per
channel_group x device_category x step.

| column | meaning |
|---|---|
| channel_group, outside_baseline, device_category | see above |
| step_order | 0 = session, 1 = view_item, 2 = add_to_cart, 3 = begin_checkout, 4 = add_shipping_info, 5 = add_payment_info, 6 = purchase |
| step_name | the event name for the step (`session` for step 0) |
| sessions_at_step | sessions that reached the step |

Step conversion = `SUM(sessions_at_step)` at a step / the same at the step before. Because the funnel is open, some
sessions reach a step without the one before it (most of all begin_checkout without add_to_cart), so a step's count
isn't always a subset of the previous step's.

## dash_weekly.csv

One row per ISO week (Monday start) x channel_group.

| column | meaning |
|---|---|
| week_start | Monday of the week, YYYY-MM-DD |
| channel_group, outside_baseline | see above |
| partial_week | TRUE for the week starting 2020-10-26, which holds only Nov 1 |
| holiday_label | Black Friday week, Cyber Monday week, Christmas week, or blank |
| sessions, purchase_sessions, transactions, revenue_usd | as in dash_channel_device.csv |

Two caveats for the revenue line: purchases from Nov 1 to Nov 10 have no transaction_id, so their revenue can't be
deduplicated; and revenue in the week starting 2021-01-25 is understated by \$0 purchases with no id.

## dash_products.csv

One row per item_name.

| column | meaning |
|---|---|
| item_name | item name; placeholder names (`(not set)`, `<Other>`, empty, `NULL`) are kept as their own rows |
| item_category | one category per item: the category it was most often bought under, or for an item never bought, the one it most often appeared under (placeholder categories only if there is nothing else). Items carry many categories in this data, because a view takes the category of the page its list was on |
| viewing_sessions | sessions that fired view_item listing the item |
| cart_sessions | sessions that fired add_to_cart listing the item |
| purchase_sessions | sessions that bought the item |
| item_revenue_usd | item revenue from deduplicated purchase rows; it sums to slightly less than session revenue because some purchase item rows have no item revenue |
| rankable_by_rate | TRUE if the item has at least 100 viewing sessions and a real name; only these belong in a view-to-purchase ranking |
| is_placeholder_name | TRUE if item_name is a placeholder; never rank these |

A "view" here mostly means the item appeared in a 12-item list, so view-to-purchase rate
(`SUM(purchase_sessions) / SUM(viewing_sessions)`) is weak evidence; rank products by revenue and purchase sessions.
Purchase sessions can't be summed across items into a site total, because one session can buy several items.

## dash_opportunity.csv

The 11 channel x step cells sized in Stage 6b, ranked by what-if revenue. These are fixed results for those cells,
not counts to re-aggregate, so this is the one file with rates in it. A what-if, not a forecast.

| column | meaning |
|---|---|
| rank | 1 = largest what-if revenue |
| channel | tested channel |
| step | the funnel step, as previous step -> step |
| sessions_prev_step | the channel's sessions at the previous step |
| channel_step_rate_pct | the channel's step conversion, % |
| baseline_step_rate_pct | the pooled step conversion of the 5 tested channels, % |
| extra_sessions_at_step | sessions_prev_step x (baseline rate - channel rate) |
| downstream_rate_to_purchase_pct | the channel's purchase sessions / its sessions at the step, % |
| extra_purchase_sessions | extra_sessions_at_step x downstream rate |
| revenue_per_purchase_session_usd | the channel's revenue / its purchase sessions |
| whatif_revenue_usd | extra_purchase_sessions x revenue per purchase session, over the three months |
| low_usd, high_usd | the same, using the upper and lower bounds of the Wilson 95% interval of the channel's step rate; this covers only that step's uncertainty |
