"""Check that every number quoted in README.md and SUMMARY.md matches the results.

Each entry in CHECKS gives the exact text as it appears in the write-up (with \\$ read as $), where the value comes
from, and how it is rounded for display. Values come from results/results.json or from the dashboard CSVs in
results/dashboard/. A few are computed from those CSVs the same way the notebook computes them (Wilson intervals,
pooled rates, the Holm-corrected channel tests), so they can be checked without BigQuery. The script fails if:

- the value, rounded the same way, doesn't produce the text shown;
- an entry's text appears in neither file (a stale entry); or
- a file contains a number that no entry accounts for, other than the method and design constants in ALLOWED
  (CI level, cost cap, sandbox expiry, thresholds and so on), which aren't results.

Run from the project root:  python src/check_report_numbers.py
"""

import json
import re
import sys
from datetime import date
from pathlib import Path

import pandas as pd
from statsmodels.stats.multitest import multipletests
from statsmodels.stats.proportion import proportion_confint, proportions_ztest

ROOT = Path(__file__).resolve().parents[1]
R = json.loads((ROOT / "results" / "results.json").read_text())
DASH = ROOT / "results" / "dashboard"
FILES = [ROOT / "SUMMARY.md", ROOT / "README.md"]

cd = pd.read_csv(DASH / "dash_channel_device.csv")
fs = pd.read_csv(DASH / "dash_funnel_steps.csv")
wk = pd.read_csv(DASH / "dash_weekly.csv")
prod = pd.read_csv(DASH / "dash_products.csv")
opp = pd.read_csv(DASH / "dash_opportunity.csv")


# Values computed from the CSVs, the same way the notebook computes them.
def wilson(k, n):
    lo, hi = proportion_confint(k, n, alpha=0.05, method="wilson")
    return 100 * lo, 100 * hi


TOT = cd[["sessions", "purchase_sessions", "transactions", "revenue_usd"]].sum()
CH = cd.groupby(["channel_group", "outside_baseline"], as_index=False)[
    ["sessions", "purchase_sessions", "transactions", "revenue_usd"]].sum().set_index("channel_group")
BASE = CH[~CH.outside_baseline]
POOLED = BASE[["sessions", "purchase_sessions", "revenue_usd"]].sum()

# Each tested channel against the other tested channels pooled, Holm across them (Stage 6 test rule).
p_raw = []
for ch, row in BASE.iterrows():
    rest = BASE.drop(ch)[["sessions", "purchase_sessions"]].sum()
    p_raw.append(proportions_ztest([row.purchase_sessions, rest.purchase_sessions], [row.sessions, rest.sessions])[1])
P_HOLM = multipletests(p_raw, method="holm")[1]

STEP = fs.groupby("step_name").sessions_at_step.sum()
DEV = fs.groupby(["device_category", "step_name"]).sessions_at_step.sum().unstack()
WEEK = wk.groupby("week_start")[["sessions", "purchase_sessions", "revenue_usd"]].sum()
PEAK = WEEK.loc[R["holiday_peak_week"]]
NAMED = prod[~prod.is_placeholder_name]
TOP_REV = NAMED.sort_values("item_revenue_usd", ascending=False).iloc[0]
TOP_PS = NAMED.sort_values("purchase_sessions", ascending=False).iloc[0]
TOP_OPP = opp[opp["rank"] == 1].iloc[0]
PAID_SAME_STEP = opp[(opp.channel == "Paid Search") & (opp.step == TOP_OPP.step)].iloc[0]


# Display formats, matching how the write-up rounds each kind of number.
def n(v):
    return f"{int(v):,}"


def pct(v, d=2):
    return f"{v:.{d}f}%"


def usd(v, d=0):
    return f"${v:,.{d}f}"


def ci(lo, hi):
    return f"{lo:.2f}% to {hi:.2f}%"


def day(iso):
    d = date.fromisoformat(iso)
    return f"{d:%b} {d.day}"


def holm_each(ps):
    return "Holm p < 0.001 for each" if max(ps) < 0.001 else f"Holm p up to {max(ps):.3f}"


# (text as shown, source, function giving the expected text)
CHECKS = [
    # Dataset profile
    ("4,295,584", "results.json dataset_event_count", lambda: n(R["dataset_event_count"])),
    ("270,154", "results.json dataset_user_count", lambda: n(R["dataset_user_count"])),
    ("92 days", "results.json dataset_day_count", lambda: f"{R['dataset_day_count']} days"),
    # Totals
    ("360,129", "results.json sessions_total", lambda: n(R["sessions_total"])),
    ("4,848", "results.json funnel_open_purchase_sessions", lambda: n(R["funnel_open_purchase_sessions"])),
    ("5,372", "dash_channel_device.csv transactions", lambda: n(TOT.transactions)),
    ("$340,647", "dash_channel_device.csv revenue_usd", lambda: usd(TOT.revenue_usd)),
    ("1.35%", "dash_channel_device.csv purchase_sessions / sessions", lambda: pct(100 * TOT.purchase_sessions / TOT.sessions)),
    ("$0.95", "dash_channel_device.csv revenue / sessions", lambda: usd(TOT.revenue_usd / TOT.sessions, 2)),
    ("$63.41", "dash_channel_device.csv revenue / transactions", lambda: usd(TOT.revenue_usd / TOT.transactions, 2)),
    # Funnel
    ("77,020", "results.json funnel_open_view_item_sessions", lambda: n(R["funnel_open_view_item_sessions"])),
    ("15,188", "results.json funnel_open_add_to_cart_sessions", lambda: n(R["funnel_open_add_to_cart_sessions"])),
    ("80.28%", "results.json biggest_drop_pct", lambda: pct(R["biggest_drop_pct"])),
    ("80.00% to 80.56%", "dash_funnel_steps.csv, Wilson on add_to_cart / view_item",
     lambda: ci(*[100 - v for v in reversed(wilson(STEP.add_to_cart, STEP.view_item))])),
    ("3,056", "results.json closed_funnel_purchase_sessions_dropped", lambda: n(R["closed_funnel_purchase_sessions_dropped"])),
    ("63.04%", "results.json closed_funnel_pct_purchase_sessions_dropped",
     lambda: pct(R["closed_funnel_pct_purchase_sessions_dropped"])),
    # Channels
    ("3.92%", "results.json conv_rate_by_channel.Referral", lambda: pct(R["conv_rate_by_channel"]["Referral"])),
    ("0.15%", "results.json conv_rate_by_channel.Affiliate", lambda: pct(R["conv_rate_by_channel"]["Affiliate"])),
    ("3.70% to 4.16%", "dash_channel_device.csv, Wilson for Referral",
     lambda: ci(*wilson(CH.loc["Referral", "purchase_sessions"], CH.loc["Referral", "sessions"]))),
    ("0.04% to 0.54%", "dash_channel_device.csv, Wilson for Affiliate",
     lambda: ci(*wilson(CH.loc["Affiliate", "purchase_sessions"], CH.loc["Affiliate", "sessions"]))),
    ("1.75%", "dash_channel_device.csv, tested channels pooled", lambda: pct(100 * POOLED.purchase_sessions / POOLED.sessions)),
    ("$1.18", "dash_channel_device.csv, tested channels pooled", lambda: usd(POOLED.revenue_usd / POOLED.sessions, 2)),
    ("$2.68", "results.json rev_per_session_by_channel.Referral", lambda: usd(R["rev_per_session_by_channel"]["Referral"], 2)),
    ("$0.12", "results.json rev_per_session_by_channel.Affiliate", lambda: usd(R["rev_per_session_by_channel"]["Affiliate"], 2)),
    ("Holm p < 0.001 for each", "dash_channel_device.csv, z-tests with Holm", lambda: holm_each(P_HOLM)),
    ("177,654", "dash_channel_device.csv, tested channels' sessions", lambda: n(POOLED.sessions)),
    ("49%", "dash_channel_device.csv, tested channels' share of sessions", lambda: pct(100 * POOLED.sessions / TOT.sessions, 0)),
    ("1 purchase session in 94,554", "dash_channel_device.csv, No session source",
     lambda: f"{n(CH.loc['No session source', 'purchase_sessions'])} purchase session in "
             f"{n(CH.loc['No session source', 'sessions'])}"),
    ("197 sessions", "dash_channel_device.csv, Other", lambda: f"{n(CH.loc['Other', 'sessions'])} sessions"),
    ("32.90%", "results.json pct_sessions_unknown_channel", lambda: pct(R["pct_sessions_unknown_channel"])),
    ("17.72%", "results.json pct_sessions_self_referral", lambda: pct(R["pct_sessions_self_referral"])),
    ("-22.50 pp", "results.json heatmap_biggest_gap_pp", lambda: f"{R['heatmap_biggest_gap_pp']:.2f} pp"),
    # Device
    ("-1.58 pp", "results.json mobile_vs_desktop_checkout_gap", lambda: f"{R['mobile_vs_desktop_checkout_gap']:.2f} pp"),
    ("1.58 pp", "results.json mobile_vs_desktop_checkout_gap", lambda: f"{abs(R['mobile_vs_desktop_checkout_gap']):.2f} pp"),
    ("44.59%", "dash_funnel_steps.csv, mobile purchase / begin_checkout",
     lambda: pct(100 * DEV.loc["mobile", "purchase"] / DEV.loc["mobile", "begin_checkout"])),
    ("43.01%", "dash_funnel_steps.csv, desktop purchase / begin_checkout",
     lambda: pct(100 * DEV.loc["desktop", "purchase"] / DEV.loc["desktop", "begin_checkout"])),
    # Holiday trend
    ("2020-12-07", "results.json holiday_peak_week", lambda: R["holiday_peak_week"]),
    ("Dec 7", "results.json holiday_peak_week", lambda: day(R["holiday_peak_week"])),
    ("$59,222", "results.json holiday_peak_revenue", lambda: usd(R["holiday_peak_revenue"])),
    ("38,729", "dash_weekly.csv, sessions in the peak week", lambda: n(PEAK.sessions)),
    ("1.99%", "dash_weekly.csv, conversion in the peak week", lambda: pct(100 * PEAK.purchase_sessions / PEAK.sessions)),
    ("1.86% to 2.14%", "dash_weekly.csv, Wilson for the peak week", lambda: ci(*wilson(PEAK.purchase_sessions, PEAK.sessions))),
    ("Oct 26", "dash_weekly.csv, the partial week", lambda: day(wk.loc[wk.partial_week, "week_start"].iloc[0])),
    ("Jan 25", "dash_weekly.csv, the last week", lambda: day(wk.week_start.max())),
    # Opportunity
    ("$10,544", "results.json top_opportunity.whatif_revenue", lambda: usd(R["top_opportunity"]["whatif_revenue"])),
    ("$8,882 to $12,165", "results.json top_opportunity.low / high",
     lambda: f"{usd(R['top_opportunity']['low'])} to {usd(R['top_opportunity']['high'])}"),
    ("3.10%", "top_opportunity.whatif_revenue / dash_channel_device.csv revenue",
     lambda: pct(100 * R["top_opportunity"]["whatif_revenue"] / TOT.revenue_usd)),
    ("39.68%", "dash_opportunity.csv rank 1 channel_step_rate_pct", lambda: pct(TOP_OPP.channel_step_rate_pct)),
    ("58.06%", "dash_opportunity.csv rank 1 baseline_step_rate_pct", lambda: pct(TOP_OPP.baseline_step_rate_pct)),
    ("35.56%", "dash_opportunity.csv, Paid Search at the same step", lambda: pct(PAID_SAME_STEP.channel_step_rate_pct)),
    # Products
    ("$13,152", "dash_products.csv, top item by revenue", lambda: usd(TOP_REV.item_revenue_usd)),
    ("Super G Unisex Joggers had the most purchase sessions (227)", "dash_products.csv, top item by purchase sessions",
     lambda: f"{TOP_PS.item_name} had the most purchase sessions ({n(TOP_PS.purchase_sessions)})"),
    ("$340,601", "results.json item_revenue_usd", lambda: usd(R["item_revenue_usd"])),
    ("$46", "results.json item_vs_session_revenue_gap_usd", lambda: usd(R["item_vs_session_revenue_gap_usd"])),
    # Data quality
    ("906 of 5,692", "results.json dq_no_id_purchase_events / dq_purchase_events",
     lambda: f"{n(R['dq_no_id_purchase_events'])} of {n(R['dq_purchase_events'])}"),
    ("before begin_checkout in 1,038 purchase sessions", "results.json purchase_sessions_shipping_before_checkout",
     lambda: f"before begin_checkout in {n(R['purchase_sessions_shipping_before_checkout'])} purchase sessions"),
    ("421 before Nov 11", "results.json dq_purchases_before_first_id / dq_first_date_with_txn_id",
     lambda: f"{n(R['dq_purchases_before_first_id'])} before {day(R['dq_first_date_with_txn_id'])}"),
    ("421 purchase events before Nov 11", "results.json dq_purchases_before_first_id / dq_first_date_with_txn_id",
     lambda: f"{n(R['dq_purchases_before_first_id'])} purchase events before {day(R['dq_first_date_with_txn_id'])}"),
    ("450 of 5,372", "results.json dq_zero_revenue_transactions / dash_channel_device.csv transactions",
     lambda: f"{n(R['dq_zero_revenue_transactions'])} of {n(TOT.transactions)}"),
    ("326 ids repeat: 311 within one session", "results.json dq_repeated_txn_ids / dq_repeated_same_session",
     lambda: f"{n(R['dq_repeated_txn_ids'])} ids repeat: {n(R['dq_repeated_same_session'])} within one session"),
    ("15 across different users", "results.json dq_repeated_across_users",
     lambda: f"{n(R['dq_repeated_across_users'])} across different users"),
    ("3 of 4,848 purchase sessions", "results.json dq_purchase_sessions_without_checkout",
     lambda: f"{n(R['dq_purchase_sessions_without_checkout'])} of {n(R['funnel_open_purchase_sessions'])} purchase sessions"),
    ("5,272 sessions", "results.json dq_sessions_without_session_start",
     lambda: f"{n(R['dq_sessions_without_session_start'])} sessions"),
    ("121.62%", "results.json dq_user_medium_share_sum_pct", lambda: pct(R["dq_user_medium_share_sum_pct"])),
    ("41,164 of 270,154 users", "results.json dq_users_2plus_first_mediums / dataset_user_count",
     lambda: f"{n(R['dq_users_2plus_first_mediums'])} of {n(R['dataset_user_count'])} users"),
    ("144,192 view_item events", "results.json dq_view_item_events_without_items",
     lambda: f"{n(R['dq_view_item_events_without_items'])} view_item events"),
    ("90.80%", "results.json dq_pct_view_item_events_with_12_items", lambda: pct(R["dq_pct_view_item_events_with_12_items"])),
    # Cost
    ("15,403,599,646", "results.json total_bytes_processed", lambda: n(R["total_bytes_processed"])),
    ("14.35 GiB", "results.json total_bytes_processed", lambda: f"{R['total_bytes_processed'] / 2**30:.2f} GiB"),
]

# Method and design constants, not results: they may appear without an entry.
ALLOWED = [
    r"(?m)^\s*\d+\.\s",  # numbered-list markers
    r"\bStage \d+\b",  # stage numbers
    r"2020-11-01 to 2021-01-31",  # the dataset's date range
    r"\bNov 1\b(?! *\d)",  # the dataset's first day
    r"95% (?:CI|intervals?)",  # CI level
    r"over 5 GB",  # my dry-run cost cap
    r"\b60 days\b",  # sandbox table and partition expiry
    r"\b(?:list of|exactly) 12\b",  # the 12-item list size behind dq_view_item_events_with_12_items
    r"\$0(?![.,\d])",  # zero-revenue purchases, a definition
    r"Python 3\.12",  # minimum Python version
]

NUMBER = re.compile(r"(?<![\w.$])[-+]?\$?\d[\d,]*(?:\.\d+)?%?")


def strip_non_prose(text):
    # Code blocks, inline code and link targets hold commands and paths, not quoted results.
    text = re.sub(r"```.*?```", " ", text, flags=re.S)
    text = re.sub(r"`[^`]*`", " ", text)
    text = re.sub(r"\]\([^)]*\)", "] ", text)
    return text.replace("\\$", "$")


def main():
    problems, rows, used = [], [], set()
    texts = {path.name: strip_non_prose(path.read_text()) for path in FILES}

    for shown, source, fmt in CHECKS:
        try:
            expected = fmt()
        except (KeyError, IndexError) as e:
            problems.append(f"{shown!r}: source missing ({source}): {e!r}")
            rows.append((shown, "-", "FAIL"))
            continue
        where = [name for name, text in texts.items() if shown in text]
        if expected != shown:
            problems.append(f"{shown!r} doesn't match its source, which gives {expected!r} ({source})")
        if not where:
            problems.append(f"{shown!r} isn't in README.md or SUMMARY.md (stale entry)")
        rows.append((shown, ", ".join(where) or "-", "OK" if expected == shown and where else "FAIL"))
        used.add(shown)

    # Every number left after removing checked texts and allowed constants is unaccounted for.
    for name, text in texts.items():
        rest = text
        for shown in sorted(used, key=len, reverse=True):
            rest = rest.replace(shown, " ")
        for pattern in ALLOWED:
            rest = re.sub(pattern, " ", rest)
        for line in rest.splitlines():
            for token in NUMBER.findall(line):
                problems.append(f"{name}: unchecked number {token!r} in: {line.strip()[:100]}")

    width = max(len(r[0]) for r in rows)
    for shown, where, status in rows:
        print(f"{status:4}  {shown:<{width}}  {where}")
    print(f"\n{sum(r[2] == 'OK' for r in rows)} of {len(rows)} quoted numbers match results.json or the dashboard CSVs "
          f"(checked in {', '.join(texts)}).")
    if problems:
        print("\nPROBLEMS:")
        for p in problems:
            print(f"- {p}")
        sys.exit(1)
    print("No unchecked numbers left in either file.")


if __name__ == "__main__":
    main()
