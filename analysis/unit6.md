# Unit 6: Window Functions and Analytics

**Database:** `ex603_data` (course-provided `social.sql`)
**Roles:** actor = `users`, producer = `posts`, event = `likes` (reactions)
**Metric:** `likes.dwell_ms`, the time a user spent on a post before reacting
**Failure:** a reaction removed as spam (`reaction_status = 'removed' AND removal_reason = 'Spam detected'`), the same definition Units 3, 4 and 5 used
**Where the earlier units left off:** 12 of 200 reactions are spam removals (6 percent). Post_02 (3 of 16) and Post_03 (2 of 13) have the highest rates. Post_14 and Post_15 have no rows in the reaction log.

Queries are in [`queries/unit6/q6_1.sql`](../queries/unit6/q6_1.sql), [`queries/unit6/q6_2.sql`](../queries/unit6/q6_2.sql) and [`queries/unit6/q6_3.sql`](../queries/unit6/q6_3.sql). The closing memo is in [`unit6-finding.md`](unit6-finding.md).

## Task 6.1: Compute across a window without collapsing

### What the queries returned

**Partitioned average (6.1-1 and 6.1-1b).** `AVG(dwell_ms) OVER (PARTITION BY post_id)` returns 200 rows, one per reaction, each carrying its own post's average dwell time. The `GROUP BY` version returns 13 rows, one per post that has reactions. The averages are identical in both. What the `GROUP BY` version loses is everything about the individual reaction: `like_id`, `liked_at`, `reaction_status` and the reaction's own `dwell_ms`. Once the rows are collapsed there is nothing left to compare the average against.

**Three rankings (6.1-2).** Ranking the 15 posts by number of reactions shows four ties, at 18, 16, 11 and 0 reactions. Post_05 and Post_07 both have 18. `ROW_NUMBER()` gives them 4 and 5, and only because I added `post_title` as a tiebreak. `RANK()` and `DENSE_RANK()` give both of them 4. The next post, Post_12, is 6 under `RANK()` and 5 under `DENSE_RANK()`. By the last row the three functions have drifted to 15, 14 and 11 for the same list.

**Four bands (6.1-3).** `NTILE(4)` splits 15 posts into bands of 4, 4, 4 and 3. The boundary between band 1 and band 2 falls inside the tie at 18: Post_05 is in the top band and Post_07 is in the second, with identical reaction counts. `NTILE` deals out rows, not values, so the only thing separating them is the alphabetical tiebreak.

### Write-up

1. **Write a question that needs each row shown next to its group's average. Explain why the group average alone cannot answer it.** "Which reactions had an unusually short or long dwell time for the post they were on?" The same raw number means different things on different posts. A dwell of 20,020 ms on Post_11 is about 8,079 ms above that post's average of 11,941 ms. A dwell of 20,170 ms on Post_05 is about 2,887 ms below that post's average of 23,057 ms. Judging either one needs the reaction and its post's average on the same row. `GROUP BY` returns the 13 averages but drops the 200 reactions, so the comparison has nothing on the other side. Getting both without a window function means computing the averages in a subquery and joining them back to `likes`, which is two passes to do what the window does in one.

2. **Name a platform feature that would use your ranking, and explain which of the three functions it should use and why.** A "Most Reacted Posts" leaderboard shown to creators, in the style of league standings. It should use `RANK()`. Two posts with 18 reactions have earned the same position, and `ROW_NUMBER()` would put one above the other based on nothing but the title, which a creator would rightly call unfair. `DENSE_RANK()` treats the tie fairly but then understates how far down the next post is: Post_12 would be shown as fifth when five posts are ahead of it. `RANK()` shows the tie as a tie and puts the next post sixth, which matches how standings are normally read. I would use `DENSE_RANK()` instead only if the ranking fed payout tiers, where "the third tier" has to exist even after ties. I would not use `NTILE(4)` for anything creators can see, because it placed two posts with equal counts in different bands.

## Task 6.2: Compare each row to its neighbors

### What the queries returned

**Row to row (6.2-A).** For Post_02, the 16 reactions in time order show no steady trend in dwell time. The largest swings are +27,980 ms on May 4 and -32,590 ms on the very next reaction. The first row has no previous value and the last has no next value, so `LAG` and `LEAD` return NULL there. The four removed reactions are stored with `dwell_ms = 0`, so each removal appears as a drop of the full previous value.

**Cumulative and smoothed (6.2-B).** I set a target of no more than 10 spam removals for 2023, which is 5 percent of the 200 reactions. Walking through the reactions in time order, the running total reaches 10 on September 4 and finishes the year at 12, or 120 percent of the target. The moving spam rate over the last 30 reactions never rises above 10.00 percent (3 of 30). It reaches that level in May, June and September, falls to 0.00 percent from October 17 through December 13, and ends the year at 6.67 percent after two removals in December.

**ROWS and RANGE.** `ROWS` counts physical rows, so two rows with the same `ORDER BY` value still get different running totals, one after the other. `RANGE` treats rows with the same `ORDER BY` value as peers and includes all of them at once, so tied rows show the same total. Every `liked_at` in this dataset is unique, so the two would agree here, but they would differ if I ordered by the date alone, since 200 reactions fall on 155 distinct days.

**Where the series stops (6.2-C).** Using `LAG()` to measure the days between consecutive reactions on the same post, and keeping only gaps of 60 days or more, returns 11 gaps across 9 posts. The longest is on Post_09: one reaction on January 5, then nothing until April 28, a gap of 113 days. Two supporting queries (6.2-C2 and 6.2-C3) check whether the reaction log itself was running during those gaps; I use them in question 4 below.

### Write-up

1. **What would a large delta tell someone about your platform, and what should they do about it?** A large delta means two consecutive reactions on the same post came from very different levels of attention. On its own, one large delta is noise; Post_02 swings by 30,000 ms between ordinary active reactions. The pattern worth acting on is a drop to exactly zero, because in this data a dwell of 0 only occurs on removed reactions. Someone watching a post should not chase every swing. They should look at the status of the reaction on the low side of the drop, and if a post shows several drops to zero close together, pull the accounts behind them for review, which is the account-level check the Unit 5 memo recommended.

2. **Why does a running total answer a question that a plain SUM cannot?** A plain `SUM` gives one number, 12 spam removals for the year. It says the target of 10 was missed but not when or how. The running total keeps every reaction and shows the path: 2 by the end of January, 7 by mid-June, the target reached on September 4, then nothing for three months before two more in December. That tells leadership the budget was used up with nearly four months left, and that the overshoot came entirely from December. Neither fact is available from the total.

3. **Why did you pick your moving-average window size? A different size tells a different story.** I used 30 reactions. At a 6 percent spam rate, a 10-reaction window would read 0 percent most of the time and jump to 10 or 20 percent on a single removal, which looks like a crisis every few weeks. A 100-reaction window would cover half the year and flatten the quiet stretch in October and November out of existence. Thirty is large enough that one removal moves the rate by 3.33 points instead of 10, and small enough to show the fall and the December return. `ROWS` counts rows, not days, so a 30-reaction window here covers between 38 and 72 calendar days depending on how busy the platform was. I added a column showing that span so the rate is not mistaken for a monthly figure.

4. **What does a gap mean in your platform: a data quality problem, a real stop in activity, or a side effect of how events were recorded? Say which one yours is and how you know.** Mine is a side effect of how events were recorded. Three things point that way. First, the gaps are not confined to one post: 9 of the 13 posts with reactions have at least one gap of 60 days or more, which is not what one creator leaving looks like. Second, the reaction log was working the whole time. During Post_09's 113 days of silence the platform recorded 61 reactions on other posts (6.2-C2), and the longest stretch with no reactions anywhere all year is 10 days (6.2-C3), so this was not an outage. Third, the log is thin compared with what the posts themselves report. Post_09 has 14 rows in `likes` but a stored `like_count` of 381. With only a small share of reactions present in the log, long gaps on a single post are expected. What I cannot tell from the data is whether real reactions happened during the gap and were not kept. Post_09 is also currently hidden (`is_visible = false`), but the table has no date for when that happened, so I cannot say whether the gap lines up with it. The right response is the reconciliation the Unit 5 memo already asked for, not a conversation with the creator.

## Task 6.3: Build the reporting patterns

### What the queries returned

**Top N per category (6.3-A).** Ranking reactions by dwell time within each post and keeping ranks 1 to 3 returns 39 rows, three for each of the 13 posts with reactions. `FIRST_VALUE(dwell_ms)` puts each post's best dwell time on every row, so the query can also show how far the second and third reactions sit behind the first. The highest single value is 70,860 ms on Post_04. No removed reaction appears in any top three.

**Ties at third place.** I used `RANK()`, so two reactions tied for third would both be returned. No two reactions on the same post share a dwell time in this dataset, so every post returns exactly three rows, but the query would not silently drop one of two equal reactions if that changed.

**Period over period (6.3-B).** Grouping by calendar month gives 12 rows, January to December 2023, and the adjacency check confirms no month is missing, so `LAG` always compares against the true prior month. Spam removals stay between 0 and 2 in every month. There were 7 in the first half of the year (101 reactions) and 5 in the second half (99 reactions). October and November had none, and December had 2. The percent-change column is blank in March, May, November and December, because the month before each had zero removals and `NULLIF` turns that division by zero into NULL.

### Write-up

1. **Name the feature in your platform that top-N would power. Explain why three is the right number, rather than one or ten.** A "Most Engaged Fans" strip on each post, showing the creator the three reactions that came after the longest time spent on the post. One is too fragile: the top reaction on Post_04 is 70,860 ms, more than 51,000 ms above that post's average, and a single outlier like that says little about the audience. Ten is more than the data can support. Post_04 has only 6 reactions and 2 of them are removals with a dwell of 0, so a top ten would pad the list with removed reactions. Three fits on a phone screen, shows whether the top result is typical or a one-off through the gap to second and third, and every post with reactions can fill it with real engagement.

2. **What would a large month-over-month change mean in your domain, and what should someone do about it?** At the current volume, not much by itself. Monthly spam removals move between 0 and 2, so going from 1 to 2 reads as +100 percent and going from 2 to 0 reads as -100 percent, and both are within normal variation. A large change would be worth acting on when the count behind it is also large. I would set the rule on the count, not the percentage: three or more spam removals in a month, which has not happened in this data, triggers a review of the accounts behind them. The percentage is still worth keeping on the report next to the change in reaction volume, so a rise in spam can be read against a rise in activity. A number nobody acts on is not a metric, and at this scale the percent change alone is that number.

## Reflection: a question that is easy with a window function and awkward with GROUP BY

The question I would bring to this platform is: "For each spam removal, how long had it been since the previous spam removal on the same post?" A trust team wants this because removals that arrive close together suggest a coordinated push, while removals months apart look like background noise.

With a window function it is one expression: `liked_at - LAG(liked_at) OVER (PARTITION BY post_id ORDER BY liked_at)`, filtered to the removed rows. Each removal keeps its own row and gains the time since the one before it.

`GROUP BY` cannot do this, because the answer is not a property of a group. It is a relationship between one row and its neighbor. Grouping by post can return the first removal, the last removal and the count, but collapsing the rows discards the order between them, and the spacing is exactly what was asked for. Without a window function I would need a self join that matches each removal to the latest earlier removal on the same post, using a correlated subquery to find it. That works, but it is harder to read and easier to get wrong, and it repeats work for every row. The window function says what I mean: look at the row before this one.
