# E-Commerce Conversion Funnel and Channel Analysis

Google Merchandise Store GA4 data · BigQuery SQL · Looker Studio

> I modeled three months of GA4 event data in BigQuery into a session-level funnel, compared conversion by channel and device, and built a Looker Studio dashboard. The largest drop-off is from product view to add to cart, where 80.28% of sessions stop. The largest what-if gap, Direct traffic at the shipping-to-payment step, would add about \$10,544 if closed to the baseline rate (a what-if, not a forecast).

## Overview

The Google Merchandise Store sells Google-branded clothing, drinkware and stationery. I used Google's public GA4 sample of its site to answer six questions: where shoppers drop out of the funnel, which channels and devices bring shoppers who buy, how the holidays changed things, what sells, and which gap would be worth the most to close.

Over 360,129 sessions, 4,848 were purchase sessions (1.35%), bringing in \$340,647 across 5,372 transactions. A one-page summary for a marketing lead is in [SUMMARY.md](SUMMARY.md), and every step, check and decision is in [the notebook](notebooks/ga4_funnel_analysis.ipynb).

This is an observational analysis: it describes what happened, not what caused it. When one channel converts better than another, that says who arrived through it, not what the channel did.

## Data

- **Source:** `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` ([dataset docs](https://developers.google.com/analytics/bigquery/web-ecommerce-demo-dataset))
- **Range:** 2020-11-01 to 2021-01-31 (includes Black Friday, Cyber Monday and the holidays)
- **Size:** 4,295,584 events, 270,154 users, 92 days

## Architecture

```
public GA4 tables (events_*)
  -> stg_events        one row per event, the params I use flattened into columns
  -> sessions          one row per session: channel, device, purchases, revenue
  -> session_funnel    one row per session: open and closed flags for each funnel step
  -> aggregates        agg_funnel_by_channel, agg_weekly, agg_products (plus stg_items for item detail)
  -> CSVs              results/*.csv and results/dashboard/*.csv
  -> Google Sheets
  -> Looker Studio
```

Every query is a file in `sql/`, run from the notebook through a helper that dry-runs it first and stops if the estimate is over 5 GB. After Stage 2, every query reads `stg_events` or a table built from it, never the raw export.

**Why Google Sheets and not BigQuery for the dashboard:** I ran this in the BigQuery sandbox, where tables expire after 60 days. A dashboard reading those tables would go blank, so the notebook exports the aggregates as CSVs, the CSVs go into Google Sheets, and Looker Studio reads the sheets. The same expiry is why no table is partitioned by date: in the sandbox, a partition expires 60 days after its partition date, so every partition in this date range would be deleted as it was written. The tables are clustered instead.

## Business questions

1. **Where do shoppers drop off?** Right after viewing a product: 80.28% of the sessions that viewed a product never added one to the cart. Overall, 1.35% of sessions were purchase sessions.
2. **Which channels bring shoppers who buy?** Among the five channels I could compare, Referral converted best (3.92%) and Affiliate worst (0.15%), and all five differ from the rest of the group after Holm correction. Revenue per session follows the same order, from \$2.68 for Referral down to \$0.12 for Affiliate, against \$1.18 for the five pooled.
3. **Does device matter?** Not in this data: mobile and desktop don't differ at any funnel step after Holm correction. From checkout to purchase, mobile was at 44.59% and desktop at 43.01%, a gap of 1.58 pp that I didn't test.
4. **How did the holiday season change behavior?** Sessions, conversion and revenue all peaked in the week starting Dec 7, the week after Cyber Monday, with \$59,222 in revenue.
5. **What sells?** Hoodies and sweatshirts lead revenue: Google Zip Hoodie F/C brought in \$13,152. Super G Unisex Joggers had the most purchase sessions (227), and cheaper items such as mugs, beanies and stickers rank high on purchase sessions too.
6. **Where's the biggest opportunity?** Direct at the shipping-to-payment step: 39.68% against 58.06% for the pooled baseline. Closing that gap would add about \$10,544 (range \$8,882 to \$12,165) over the three months. This is a what-if, not a forecast, and an A/B test is the way to check it.

## Key decisions

I wrote each rule into the notebook's decisions cell before the results it affects, so the results couldn't steer them.

- **Session** = `user_pseudo_id` + `ga_session_id`. Every event has a `ga_session_id`, so no event is dropped.
- **Channel** = the first non-placeholder event-level medium in the session. GA4's user-level `traffic_source` fields describe a user's first visit, not the session, so I use them only as a robustness check.
- **Baseline:** I compare five channels: Organic Search, Direct, Referral, Paid Search and Affiliate. Self-referral (the store's own domain), Obfuscated (placeholder mediums only), No session source (no medium at all) and Other (email) are descriptive rows, never tested.
- **Tests:** each channel against the other four pooled, with a two-proportion z-test and Holm correction; Wilson 95% intervals for rates.
- **Purchase** = a session with at least one purchase event. **Revenue** counts each transaction_id once per session; a purchase with no usable id counts on its own.
- **Top of funnel** = every session, not `session_start`, because some sessions have no `session_start` event.
- **Products** are ranked by revenue and purchase sessions. A product "view" here usually means the item appeared in a list of 12, so view-to-purchase rate is a secondary, caveated table.

**Two changes I made after seeing results**, both recorded in the notebook:

1. **Open funnel as the headline.** I planned to headline the closed funnel, which counts a step only if it follows the step before. But it drops 3,056 of 4,848 purchase sessions (63.04%), mostly because add_to_cart never fired or add_shipping_info was logged a fraction of a second before begin_checkout. A funnel that excludes most real buyers measures tracking quality, not shopper behavior, so the open funnel (a session counts at a step if it did that step at all) is the headline and the closed funnel is reported as a tracking-quality finding.
2. **Other excluded from the tests.** In the first run of the channel analysis, Other came out as the best channel and the biggest heatmap gap. Other is all email, which I had already decided not to analyze, so it should never have been tested. I made it a descriptive row and reran the tests on the five channels.

## SQL files

Files run in the order the notebook calls them. Files that build a table are in bold.

| File | What it does |
|---|---|
| `00_connection_test.sql` | Dataset profile: event, user and day counts |
| `01a_date_coverage.sql` | Events per day, to confirm no day is missing |
| `01b_event_counts.sql` | Events by name, and whether every funnel event exists |
| `01c_traffic_source.sql` | User-level first-touch medium and source, with placeholder shares |
| `01d_device.sql` | Events and users by device category |
| `01e_country.sql` | Top countries by events |
| `01f_purchases.sql` | Purchase events: revenue and transaction_id coverage |
| `02a_param_keys.sql` | Which `event_params` keys exist, and on which events |
| `02b_event_medium.sql` | Event-level medium values |
| `02c_null_session.sql` | Events with no `ga_session_id` |
| `02d_session_channel_coverage.sql` | How many sessions carry a real event-level medium |
| **`03_stg_events.sql`** | **`stg_events`: one row per event, params flattened, clustered** |
| `03a_stg_checks.sql` | Staging counts against the raw tables |
| `03b_duplicate_events.sql` | Exact duplicate events |
| `03c_repeated_transactions.sql` | Repeated transaction_ids: same session or not, same revenue or not |
| `03d_cost_test_stg.sql`, `03d_cost_test_raw.sql` | The same question asked of `stg_events` and the raw export, to compare bytes |
| `04a_medium_source.sql` | Top sources within each medium |
| `04b_session_medium_counts.sql` | Sessions by first real medium, before mapping |
| **`04_sessions.sql`** | **`sessions`: one row per session with channel, device, purchases and revenue** |
| `04c_session_checks.sql` | Sessions reconciled with `stg_events` |
| `04d_channel_mapping.sql` | Each medium value and the channel it landed in |
| `04e_channel_shares.sql` | Each channel's share of sessions |
| `04f_label_summary.sql`, `04g_label_events.sql` | Which event set each session's channel, and when |
| **`05_session_funnel.sql`** | **`session_funnel`: open and closed step flags per session** |
| `05a_funnel_checks.sql` | Funnel consistency checks |
| `05b_funnel_table.sql` | Whole-site open and closed funnel |
| `05c_funnel_ties.sql` | Closed steps that share the previous step's timestamp |
| `05d_purchase_closed_failures.sql` | Where purchase sessions break the closed funnel |
| `05e_shipping_before_checkout.sql` | Time between add_shipping_info and begin_checkout when shipping comes first |
| **`06_agg_funnel_channel.sql`** | **`agg_funnel_by_channel`: channel × device × step counts** |
| `06a_agg_funnel_checks.sql` | Totals reconciled with `sessions` |
| **`07_agg_weekly.sql`** | **`agg_weekly`: week × channel counts, with holiday flags** |
| `07a_agg_weekly_checks.sql` | Totals reconciled with `sessions` |
| `07b_weekly_total.sql` | Weekly totals over all channels |
| `07c_weekly_transactions.sql` | Weekly transactions, \$0 transactions and no-id transactions |
| **`08a_stg_items.sql`** | **`stg_items`: one row per item on view_item, add_to_cart and purchase events** |
| `08b_item_placeholders.sql` | Placeholder item names and categories, and items per event |
| **`08_agg_products.sql`** | **`agg_products`: item and category counts and revenue** |
| `08c_item_revenue_reconcile.sql` | Item revenue against session revenue |
| `09c_channel_step_funnel.sql` | Open funnel counts per channel and step |
| `09a_channel_summary.sql` | Conversion, revenue and AOV per channel, for both channel definitions |
| `09b_revenue_sessions.sql` | Sessions with revenue, for the bootstrap intervals |
| `09d_device_funnel.sql` | Open and nested funnel counts per device |
| `09_dq_checks.sql` | The data-quality checks in one row |
| `10_item_category.sql` | One category per item, for the dashboard |

## Key results

| Metric | Value |
|---|---|
| Sessions | 360,129 |
| Purchase sessions | 4,848 (1.35% of sessions) |
| Transactions | 5,372 |
| Revenue | \$340,647 |
| Revenue per session | \$0.95 |
| AOV (revenue per transaction) | \$63.41 |
| Biggest drop | view_item → add_to_cart: 80.28% of sessions don't continue |
| Closed funnel (tracking-quality finding) | Drops 3,056 of 4,848 purchase sessions (63.04%) |
| Best tested channel | Referral, 3.92% conversion (95% CI 3.70% to 4.16%) |
| Worst tested channel | Affiliate, 0.15% conversion (95% CI 0.04% to 0.54%) |
| Pooled baseline (five tested channels) | 1.75% conversion, \$1.18 revenue per session |
| Sessions in the channel comparison | 177,654 (49% of sessions) |
| Biggest channel step gap (untested) | Paid Search at add_shipping_info → add_payment_info, -22.50 pp against the baseline |
| Mobile vs desktop, checkout to purchase | Desktop minus mobile -1.58 pp (untested); no step differs after Holm |
| Peak revenue week | Week of 2020-12-07, \$59,222 |
| Top what-if (not a forecast) | Direct at add_shipping_info → add_payment_info: \$10,544 (range \$8,882 to \$12,165) |
| Bytes processed by the whole notebook | 15,403,599,646 (14.35 GiB), dry-run estimate |

## Charts

The notebook saves these to `charts/`. Each title is built from the numbers under it.

**Whole-site funnel.** Open funnel over all sessions; the biggest drop is from product view to add to cart.

![Whole-site open funnel](charts/01_funnel_overall.png)

**Channel conversion and revenue per session.** The five tested channels with 95% intervals, and the descriptive groups in grey.

![Conversion and revenue per session by channel](charts/02_channel_conversion.png)

**Channel × step heatmap.** Each tested channel's step conversion against the pooled baseline. The biggest gap, Paid Search at shipping to payment, is the most extreme of many cells and wasn't tested, so it's a lead, not a finding.

![Step conversion by channel](charts/03_channel_step_heatmap.png)

**Device funnel.** Step conversion for desktop, mobile and tablet; no step differs between mobile and desktop after Holm correction.

![Step conversion by device](charts/04_device_funnel.png)

**Holiday trend.** Weekly sessions, conversion and revenue, with the partial first week marked.

![Weekly sessions, conversion and revenue](charts/05_holiday_trend.png)

**Opportunity sizing.** The what-if revenue for each eligible channel and step, with its range. A what-if, not a forecast.

![What-if revenue by channel and step](charts/06_opportunity_sizing.png)

## Dashboard

Looker Studio: [GA4 Funnel and Channel Analysis](https://datastudio.google.com/reporting/fa7f1f7f-34f2-456b-9442-954d489380f2)

The dashboard reads the CSVs in `results/dashboard/` through Google Sheets. Those files hold counts, not rates, so every rate is a ratio of sums and stays correct under any filter. [COLUMNS.md](results/dashboard/COLUMNS.md) describes every column.

**Overview.** The scorecards show totals for the selected dates and channel: with no filter, 360,129 sessions, 4,848 purchase sessions, 1.35% conversion, \$340,647 revenue, \$0.95 revenue per session and an AOV of \$63.41 (revenue per transaction, over 5,372 transactions). Weeks start on Mondays, so the first week, starting Oct 26, holds only one day of data, Nov 1. Revenue peaked in the week of Dec 7.

![Dashboard overview page](dashboard/01_overview.png)

**Open funnel.** Sessions reaching each step. The largest drop is from product view to add to cart: 77,020 sessions viewed a product and 15,188 added one to the cart.

![Dashboard funnel page](dashboard/02_funnel.png)

**Channels and devices.** The dashboard shows descriptive rates only; the tests ran in the notebook. There, all five tested channels differ from the rest of the group after Holm correction, and mobile and desktop don't differ at any step after Holm. Other is email only (197 sessions), so it's descriptive, not tested.

![Dashboard channels and devices page](dashboard/03_channels_devices.png)

**Products.** Ranked by revenue, not views: 90.80% of the product-view events that list items list exactly 12, so a "view" mostly means an item appeared in a list. Each item's category is the one it was most often bought under.

![Dashboard products page](dashboard/04_products.png)

## Limitations

From Google's dataset documentation:

- Data is obfuscated to emulate a real GA4 implementation.
- Some fields contain placeholder values: `<Other>`, `NULL`, and `''`.
- Because of obfuscation, internal consistency may be somewhat limited.

From my data-quality checks (the full table is in the notebook):

- **Channel coverage.** 32.90% of sessions have no usable channel and 17.72% are Self-referral, so the channel comparison covers 49% of sessions. Sessions with no source almost never bought (1 purchase session in 94,554), so channel rates describe sessions where attribution worked.
- **First-touch fields aren't first touch.** Users' first-touch medium shares add up to 121.62%: 41,164 of 270,154 users carry more than one. I use them only as a robustness check.
- **Transaction ids.** 906 of 5,692 purchase events have no usable transaction_id, including all 421 before Nov 11, so revenue in early November can't be deduplicated. Each counts as its own transaction; dropping them would understate revenue instead.
- **Repeated transaction ids.** 326 ids repeat: 311 within one session, which I collapse to one transaction, and 15 across different users, which I keep as separate purchases.
- **\$0 purchases.** 450 of 5,372 transactions carry \$0 revenue, all with no usable id, and the week of Jan 25 holds most of them. They count as purchases, so they lower AOV but not revenue, and that week's revenue is understated.
- **Event order.** The closed funnel drops 63.04% of purchase sessions, because add_to_cart is missing or add_shipping_info is logged just before begin_checkout. This is why the open funnel is the headline.
- **Smaller gaps.** 3 of 4,848 purchase sessions have no begin_checkout, and 5,272 sessions have no `session_start`; my funnel starts at every session, so they stay in.
- **Item lists.** 144,192 view_item events list no items, and 90.80% of those that list items list exactly 12, so product views are weak evidence of interest.
- **Revenue totals.** Item revenue is \$340,601, \$46 less than session revenue. I measure the gap but don't adjust for it, and every revenue figure here uses session revenue.
- **Bytes.** The notebook's byte counts are dry-run estimates with the cache off, not billed bytes. Billing rounds each query up slightly.

## How to run

1. Create a Google Cloud project with the BigQuery API enabled, and a dataset `funnel_analytics` (location US).
2. Authenticate: `gcloud auth application-default login`.
3. Create a `.env` file in the repo root with `GOOGLE_CLOUD_PROJECT=<project-id>`. It's in `.gitignore`, and the notebook loads the project ID from it.
4. Set up Python 3.12:
   ```bash
   python3.12 -m venv .venv
   .venv/bin/pip install -r requirements.txt
   ```
5. Run `notebooks/ga4_funnel_analysis.ipynb` top to bottom. To run it headless with the settings in `notebooks/nbconvert_config.py` (no run timestamps, so a re-run with unchanged results leaves the notebook unchanged):
   ```bash
   .venv/bin/jupyter nbconvert --config notebooks/nbconvert_config.py --to notebook --execute --inplace notebooks/ga4_funnel_analysis.ipynb
   ```
6. Check that every number in this README and the summary matches the results:
   ```bash
   .venv/bin/python src/check_report_numbers.py
   ```
