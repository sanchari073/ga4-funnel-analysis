# Summary: where the Google Merchandise Store loses shoppers

*A one-page memo for a marketing lead. Every number comes from `results/results.json` or the dashboard CSVs in `results/dashboard/`, and `src/check_report_numbers.py` checks each one.*

## The question

Where do shoppers on the Google Merchandise Store drop out between arriving and buying, which channels bring shoppers who buy, and which gap would be worth the most to close? I looked at 360,129 sessions in Google's public GA4 sample, 2020-11-01 to 2021-01-31, which covers Black Friday, Cyber Monday and the holidays.

## Findings

1. **Referral converts best and Affiliate worst.** Of the five channels I could compare, Referral sessions converted at 3.92% (95% CI 3.70% to 4.16%) and Affiliate sessions at 0.15% (95% CI 0.04% to 0.54%), against 1.75% for the five pooled. All five differ from the rest of the group after Holm correction (Holm p < 0.001 for each). This describes who arrived through each channel, not what the channel caused.
2. **The biggest drop comes right after a product view.** Of the 77,020 sessions that viewed a product, 15,188 added one to the cart, so 80.28% didn't (95% CI 80.00% to 80.56%). Overall, 1.35% of sessions were purchase sessions (4,848).
3. **Revenue peaked the week after Cyber Monday.** The week starting Dec 7 brought in \$59,222, more than any other week. It also had the most sessions (38,729) and the highest conversion, 1.99% (95% CI 1.86% to 2.14%).

## Top opportunity (what-if, not a forecast)

Direct sessions went on from shipping to payment (add_shipping_info → add_payment_info) at 39.68%, against 58.06% for the five tested channels pooled. If Direct had matched the pooled rate at that one step, with every later step at Direct's own rates, it would have added about \$10,544 over the three months (range \$8,882 to \$12,165), or 3.10% of the \$340,647 total revenue. This is a what-if, not a forecast. The range covers only the uncertainty in that one step's rate, and the gap doesn't show that the step itself loses the sales.

## Recommended next steps

1. **A/B test the shipping-to-payment step.** Test a change to the payment step against the current page and read the result for Direct, and for Paid Search, which is also low at this step (35.56%). Only a randomized test can show whether the step itself costs sales and what closing the gap is worth.
2. **Fix the tracking gaps before the next analysis.** Only 49% of sessions carry a channel I can compare, 906 of 5,692 purchase events have no usable transaction id, and add_shipping_info fires before begin_checkout in 1,038 purchase sessions. Fixing session source tagging, transaction ids and event order would let the next analysis cover all traffic and use the strict, ordered funnel.

## Caveats

- **Obfuscated sample.** Google obfuscated this data, so some fields hold placeholder values and internal consistency is limited.
- **Observational, not causal.** Every comparison describes groups of sessions. None shows what a channel or device caused.
- **Channel method and coverage.** A session's channel is the first non-placeholder event-level medium in the session. Sessions with no medium, only placeholder mediums or a referral from the store's own domain sit outside the comparison, so it covers 177,654 sessions, 49% of the total. Sessions with no source almost never bought (1 purchase session in 94,554).
- **Email not analyzed.** Email appears in only 197 sessions (the "Other" group), too few to estimate, so I describe it but never test it.
- **Revenue in early November and late January.** The 421 purchase events before Nov 11 have no transaction id, so revenue there can't be deduplicated. In the week starting Jan 25, most transactions carry \$0 revenue, so that week's revenue is understated.
