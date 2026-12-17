# E-Commerce Conversion Funnel and Channel Analysis

Google Merchandise Store GA4 data · BigQuery SQL · Looker Studio

> Modeled 3 months of GA4 event data in BigQuery into a session-level funnel, compared conversion by channel and device, and built a Looker Studio dashboard showing [RUNTIME] as the largest drop-off, worth \$[RUNTIME] if closed to the site average.

**Status:** Stage 0 (project setup) complete. Numbers marked `[RUNTIME]` are filled only from real query results.

## Overview

[RUNTIME]

This is an observational analysis: it describes what happened, not what caused it.

## Data

- **Source:** `bigquery-public-data.ga4_obfuscated_sample_ecommerce.events_*` ([dataset docs](https://developers.google.com/analytics/bigquery/web-ecommerce-demo-dataset))
- **Range:** 2020-11-01 to 2021-01-31 (includes Black Friday, Cyber Monday and the holidays)
- **Size:** [RUNTIME] events, [RUNTIME] users, [RUNTIME] days

## Architecture

Public GA4 tables → `stg_events` → `sessions` → `session_funnel` → aggregates → Looker Studio

[RUNTIME]

## Business questions

1. Where do shoppers drop off?
2. Which channels bring shoppers who buy?
3. Does device matter?
4. How did the holiday season change behavior?
5. What sells?
6. Where's the biggest opportunity?

## SQL files

| File | Builds |
|---|---|
| `sql/00_connection_test.sql` | Dataset profile: event, user and day counts |
| [RUNTIME] | [RUNTIME] |

## Key results

| Metric | Value |
|---|---|
| [RUNTIME] | [RUNTIME] |

## Charts

[RUNTIME]

## Dashboard

Looker Studio link: [RUNTIME]

Screenshots: [RUNTIME]

## Limitations

From Google's dataset documentation:

- Data is obfuscated to emulate a real GA4 implementation.
- Some fields contain placeholder values: `<Other>`, `NULL`, and `''`.
- Because of obfuscation, internal consistency may be somewhat limited.

Also: [RUNTIME]

## How to run

1. Create a Google Cloud project with the BigQuery API enabled, and a dataset `funnel_analytics` (location US).
2. Authenticate: `gcloud auth application-default login`.
3. Create a `.env` file in the repo root with `GOOGLE_CLOUD_PROJECT=<your-project-id>`.
4. Set up Python 3.12:
   ```bash
   python3.12 -m venv .venv
   .venv/bin/pip install -r requirements.txt
   ```
5. Run `notebooks/ga4_funnel_analysis.ipynb` top to bottom. To run it headless with the settings in `notebooks/nbconvert_config.py` (no run timestamps, so a re-run with unchanged results leaves the notebook unchanged):
   ```bash
   .venv/bin/jupyter nbconvert --config notebooks/nbconvert_config.py --to notebook --execute --inplace notebooks/ga4_funnel_analysis.ipynb
   ```
