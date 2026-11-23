# Unit 6 Finding: The spam problem is not getting worse, and it is too small to call better

**To:** Leadership team
**From:** Trust and Data
**Re:** Is the failure problem getting better or worse, and what the team should do next quarter

## Where this picks up

Four weeks ago a dashboard showed a failure rate nobody believed. Since then we have confirmed the number (12 of 200 reactions removed as spam, 6 percent), split it by post, named Post_02 and Post_03 as the posts with the highest rates, and found two posts missing from the reaction records altogether. The remaining question was direction: is this getting better or worse? This memo answers that for the period our data covers, January through December 2023, and sets out what we recommend for next quarter.

## The answer: holding steady, slightly lower late in the year

The problem is not getting worse. It may be getting slightly better, but the numbers are too small for us to claim that.

Spam removals never rose above 2 in any month of the year. The first half of the year had 7 removals out of 101 reactions and the second half had 5 out of 99. By quarter the counts were 4, 3, 3 and 2. That is a gentle downward drift, but each step is a single removal, and one more spam reaction in December would have erased it.

A second view agrees. Measured over the most recent 30 reactions at any point in the year, the spam rate never went above 10 percent. It fell to zero from mid-October to mid-December, the longest clean stretch of the year. Then two removals arrived within four days in December and the rate ended the year at 6.67 percent, close to where it started.

Against a ceiling of 10 spam removals for the year (5 percent of reactions), we finished at 12. The ceiling was reached on September 4, and both removals beyond it came in December.

One of those two December removals was on Post_02, the post we flagged in an earlier report. The post with the highest spam rate is still collecting spam.

## What we cannot tell you

The reaction records are thinner than they should be. Post_09, for example, has 14 reactions in the log and a stored total of 381 likes. Nine posts went 60 days or more with no recorded reactions, while the platform kept recording reactions on other posts throughout. If most reactions are not reaching the log, then the trend above describes a small sample of activity, not all of it. The direction we report is the best reading of the data we have. It is not proof of what happened on the platform.

## What to do next quarter

**1. Review the accounts behind the spam removals, starting with Post_02.** This was our recommendation in the last memo and December makes it more pressing. Post_02 has now had spam removed in January, March and December. A handful of accounts is a smaller and more fixable problem than a platform-wide trend.

**2. Reconcile the reaction log against the stored like totals before relying on any trend.** This is also carried over, and it now blocks more than payouts. Until we know whether the log is complete, we cannot say whether a quiet month is a good month or a month with missing data.

**3. Change what the dashboard reports.** Month-over-month percent change is the wrong measure at this volume. Going from 1 removal to 2 shows as a 100 percent increase, and any month that follows a clean month cannot be calculated at all, which happened four times this year. We recommend showing the spam rate over the last 30 reactions and the running count against the yearly ceiling, and alerting on a count: three or more spam removals in one month, which did not happen in 2023.

**4. Keep the ceiling and measure against it quarterly.** A ceiling of 10 for the year is roughly 2 to 3 per quarter. The fourth quarter came in at 2. Holding at or below 3 next quarter, with the account review under way, is a realistic target that would show whether the late-year improvement is real.

## Summary

The spam problem held steady through 2023 and eased slightly at the end, but two removals in December show it has not gone away, and one of them was on a post we had already flagged. Next quarter should go to the two things that would make the next answer firmer: reviewing the specific accounts involved, and confirming that the reaction log is complete.

## Where each number comes from

| Claim | Query |
|---|---|
| 0 to 2 spam removals per month; 7 of 101 in the first half, 5 of 99 in the second; quarterly counts of 4, 3, 3 and 2; no missing months; percent change blank four times | [`q6_3.sql`](../queries/unit6/q6_3.sql), 6.3-B |
| Spam rate over the last 30 reactions never above 10 percent, zero from October 17 to December 13, 6.67 percent at year end; running total reaches 10 on September 4 and ends at 12 | [`q6_2.sql`](../queries/unit6/q6_2.sql), 6.2-B |
| Post_02 removals in January, March and December | [`q6_2.sql`](../queries/unit6/q6_2.sql), 6.2-A |
| Nine posts with a gap of 60 days or more; reactions recorded elsewhere during every gap; Post_09 with 14 logged reactions and a stored total of 381 | [`q6_2.sql`](../queries/unit6/q6_2.sql), 6.2-C and 6.2-C2 |
| 12 of 200 reactions removed as spam; Post_02 and Post_03 with the highest rates | [`q4_2.sql`](../queries/unit4/q4_2.sql) |
