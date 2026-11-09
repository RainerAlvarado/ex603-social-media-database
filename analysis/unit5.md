# Unit 5: Connecting the Tables

**Database:** `ex603_data` (course-provided `social.sql`)
**Roles:** actor = `users`, producer = `posts`, event = `likes` (reactions), catalog = `hashtags`, junction = `post_hashtags`
**Failure:** a reaction removed as spam (`reaction_status = 'removed' AND removal_reason = 'Spam detected'`), the same definition Units 3 and 4 used
**Producers under review from Unit 4:** Post_02 (3 of 16 reactions removed as spam, 18.8 percent) and Post_03 (2 of 13, 15.4 percent). Post_04 (1 of 6) is on a watch list.

Queries are in [`queries/unit5/q5_1.sql`](../queries/unit5/q5_1.sql), [`queries/unit5/q5_2.sql`](../queries/unit5/q5_2.sql) and [`queries/unit5/q5_3.sql`](../queries/unit5/q5_3.sql). The recommendation memo is in [`unit5-finding.md`](unit5-finding.md).

## Task 5.1: Connect producers to their data

### What the queries returned

**Three-table join (5.1-1).** Joining `likes` to `users` and `posts` returns 200 rows, one per reaction, with the user who reacted, the post, and the timestamp. Nothing drops out. Both foreign keys on `likes` are `NOT NULL` and enforced, so every reaction has a user and a post to match.

**Junction traversal (5.1-2 and 5.1-2b).** Post_02 is tagged travel, tech and fitness. Post_03 is tagged food and tech. The one tag they share is tech. Five posts carry it, and when their spam counts are placed side by side, Post_05 (0 of 18) and Post_10 (0 of 19) are tech posts with no spam at all. The tag is shared, but it does not travel with the failures.

I counted reactions with a subquery per post rather than joining `likes` into the same query as the tags. My first exploratory version joined everything together and showed Post_02 with 48 reactions instead of 16, because each of its 16 likes was repeated once per hashtag. That is the multiplicative-rows problem from the lesson, and it is exactly the kind of number that looks plausible until it is checked against the source.

**Self join (5.1-3).** I joined `posts` to itself on `author_country` to pair each flagged post with its peers. Post_02 (Vietnam) sits next to Post_11, which has the same volume (16 reactions) but one spam removal instead of three, and Post_06, which has more volume (21) and also one. Post_03 (Brazil) has three peers with 11 to 18 reactions and 0 to 1 spam removals each. Peers with the same or higher activity fail less, so volume does not explain the flagged posts. The one difference that stands out is visibility: Post_03 is the only hidden post in its group, and it is still collecting reactions.

### Write-up

1. **What feature or report could use the three-table join, and what would it display?** A moderation activity log for the Trust and Safety team. For a post under review, it would show each reaction in time order with the user's name, the post title, the reaction status and the removal reason. That turns "Post_02 has a high spam rate" into "these three users, on these dates," which is what an investigator needs before deciding whether the problem is the post or a few accounts. The same join, filtered to active reactions, would power the user-facing "who liked this" list.

2. **Why is the junction table important for Question 2, and what would make the analysis harder without it?** A post can have several hashtags and a hashtag can sit on many posts. `post_hashtags` holds one row per pairing, so going from a post to its tags, or from a tag to its posts, is two plain equality joins. Without it, the tags would have to live on the post itself, as a comma-separated text column or a fixed set of tag columns. Finding every post tagged tech would then mean string matching or checking several columns, with nothing stopping a stray space or capital letter from splitting one topic in two. There would also be nowhere to store `tagged_on`, which describes the pairing rather than the post or the tag.

## Task 5.2: Find records that joins may exclude

### Part A: INNER JOIN against LEFT JOIN

The LEFT JOIN from `posts` to `likes` returns all 15 posts. The INNER JOIN version returns 13. Counting distinct `post_id` on each side gives 15 and 13, so **2 producers are excluded**: `post_id` 14 (Post_14) and `post_id` 15 (Post_15). They have no rows in `likes`, so the inner join has nothing to match them to, and they disappear without an error. In the LEFT JOIN they appear with 0 reactions because `COUNT(l.like_id)` counts only non-NULL values. `COUNT(*)` would have given each of them a 1 for the NULL-padded row.

### Part B: RIGHT JOIN and FULL OUTER JOIN

The RIGHT JOIN version (`likes RIGHT JOIN posts`) returns the same 15 rows. Rather than assume that, I ran an `EXCEPT` in both directions between the LEFT and RIGHT results, and it came back empty. The FULL OUTER JOIN shows 200 matched rows, 2 rows for posts with no reactions, and no rows for reactions pointing at a post that does not exist. That third category is what a full outer join can show that a left or right join alone cannot: it checks both sides at once. Here it confirms the foreign key on `likes.post_id` is doing its job. On a table loaded without that constraint, or in a reconciliation between two systems, it would be the query that surfaces orphaned events.

### Part C: NOT EXISTS and EXCEPT

Both return post 14 and post 15, and comparing the two result sets in both directions returns zero rows, so they identify the same producers. The difference is in what each can return. `NOT EXISTS` filters full rows from `posts`, so the title comes along at no cost. `EXCEPT` subtracts one list of IDs from another and gives back only the ID, so getting the name means joining back to `posts`.

### Write-up

1. **Which producers were excluded by the inner join?** Two: `post_id` 14 (Post_14) and `post_id` 15 (Post_15).

2. **What does it mean when a producer has no events, and what are some possible explanations?** In this data it means one thing for certain: no reaction to either post has been recorded in `likes`. Everything beyond that needs investigation. The follow-up query (5.2-C4) makes the question sharper. Both posts are visible and were posted in 2022, so they are neither hidden nor new. Neither has a hashtag, which makes them harder to find through topic browsing. And the posts table stores a `like_count` of 129 for Post_14 and 84 for Post_15, while the event table has zero likes for either. The possible explanations are that the posts never drew any engagement and the counter is wrong, that reactions happened but were never written to `likes` because of an ingestion gap, or that reactions were recorded and later deleted. The data shows the mismatch. It cannot say which of those is true.

3. **How could a report based only on an inner join give leadership an incomplete picture?** It would look complete. Thirteen posts, every one with real numbers, totals that add up. Nothing on the page says two posts are missing, because an inner join drops them silently. A creator-performance report built that way would never show the posts with zero engagement, which are the ones most likely to need attention, and it would hide the counter mismatch, since those posts never reach the report to be compared. The Unit 4 per-post breakdown had the same blind spot, because `GROUP BY` on the event table can only make groups out of rows that exist.

4. **Why might leadership want to identify producers who have never been active?** Because they call for a different response from the producers that fail often. A high spam rate is a trust problem with the activity a post attracts. No activity at all is a different problem: discoverability, or data that is not arriving. If creator monetization runs on reaction data, these creators may be underpaid, and if the stored like counts are what creators see on their own posts, the platform is showing numbers its own event data cannot support.

5. **What action could leadership take based on these findings?** Have the data engineering team reconcile `like_count` against the event table for every post, not just these two. If events are genuinely missing, the pipeline needs fixing before reaction data drives any payout. If the posts really had no engagement, the content team can look at why, and the missing hashtags are a concrete, cheap place to start. Any per-producer report going to leadership should be built from `posts` with a LEFT JOIN, so a producer with zero events shows up as a zero rather than vanishing.

## Task 5.3: Join performance and execution plans

### What the queries returned

**CROSS JOIN (5.3-A1 to A4).** `posts` has 15 rows and `hashtags` has 5. The CROSS JOIN returns 75 rows, and a single check query puts 15, 5, the product 75 and the actual 75 side by side. Laying the real tags over the 75-pair grid (5.3-A4) shows 25 tagged pairs and 50 untagged ones. The same row count is a warning sign when nobody asked for it: if a query on two large tables returns roughly the product of their sizes, a join condition is missing or is not selective.

**Execution plan (5.3-B1 and B2).** The plan for the three-table join from Task 5.1:

```
Sort  (Sort Key: l.liked_at)
  ->  Hash Join  (Hash Cond: l.post_id = p.post_id)
        ->  Hash Join  (Hash Cond: l.user_id = u.user_id)
              ->  Seq Scan on likes l   (rows=200)
              ->  Hash
                    ->  Seq Scan on users u   (rows=30)
        ->  Hash
              ->  Seq Scan on posts p   (rows=15)
```

PostgreSQL reads `users` and builds an in-memory hash table on `user_id`, streams every row of `likes` through it, does the same with `posts` on `post_id`, and sorts the 200 results by time. `EXPLAIN ANALYZE` confirms the estimates match reality (200, 30 and 15 rows). Each hash table uses about 10 kB in a single batch, so nothing spills to disk, the sort is an in-memory quicksort, and the whole query runs in well under a millisecond.

One thing I noticed along the way: the first time I ran `EXPLAIN`, immediately after loading the data, it estimated 100 users, 130 posts and 170 likes. PostgreSQL had not gathered statistics on the new tables yet and fell back to defaults. After `ANALYZE` the estimates matched the real counts. It did not change the plan here, but on a larger dataset a wrong estimate is exactly what leads the planner to a poor algorithm choice.

### Write-up

1. **When could a Cartesian product be useful on this platform?** Hashtag coverage. Crossing posts with hashtags gives every possible pairing, a LEFT JOIN to `post_hashtags` marks which pairs exist, and what remains is every post-and-tag combination not in use. That feeds a coverage report (posts with no tags at all, which is Post_13, Post_14 and Post_15) or a suggested-hashtags feature for creators. It stays manageable because one side is a five-row catalog. Crossing `users` with `likes` would be a mistake, not a feature.

2. **Which join algorithms did PostgreSQL choose?** Two Hash Joins (likes to users, then that result to posts), with a Seq Scan on all three tables and a Sort for the `ORDER BY`. No Nested Loop or Merge Join appears.

3. **What information in the execution plan explains those choices?** Three things. The `Hash Cond` lines show both joins are equality conditions, which is what a hash join requires. The `rows=30` and `rows=15` on the build side show the hashed inputs are tiny, and `Memory Usage: 10kB` with `Batches: 1` confirms they fit in memory comfortably. The `Seq Scan` on every table shows there is no index the planner wanted to use: the only indexes in this dataset are on primary keys and unique columns, there is nothing on `likes.user_id` or `likes.post_id`, and with tables this small, reading them whole is cheaper than any index lookup. A merge join would have needed both sides sorted on the join key first, which costs more than building two small hash tables.

4. **Why is it useful to understand the selected join algorithms?** It says what will hurt as the data grows, before it does. This plan reads every row of `likes` every time. That is free at 200 rows and a problem at 200 million, especially for a screen that only needs one post's reactions. Knowing a hash join was chosen because there is no index on the join column points straight at the fix. It is also how trouble shows up in a plan: a hash join with multiple batches means memory is spilling to disk, and estimated rows far from actual rows means stale statistics.

5. **What changes to the data or database might make another join algorithm more appropriate?** A selective filter such as `WHERE p.post_id = 2` plus an index on `likes.post_id` would favor a Nested Loop: one small outer row, then an index lookup into `likes` instead of a full scan. Two very large tables both indexed on the join column would let the planner pick a Merge Join, since the index already provides sorted order and there is no hash table to build. And a build side too large for `work_mem` would push the hash join into multiple batches, which is the point where an index-based plan starts to win. The reflection below works through these in more detail.

## Reflection: what would make PostgreSQL choose a different join algorithm?

The plan for the three-table join is two hash joins over full table scans. That choice rests on three facts about the current data, and changing any of them could change the plan.

The first is size. Users and posts are small enough that hashing them costs almost nothing, and likes has only 200 rows. If likes grew into the millions while users and posts stayed modest, the hash joins would probably survive, but the full scan of likes and the sort would come to dominate. If the posts side grew too large to hash in memory, the plan would spill to disk in batches, which the lesson describes as a sign the query needs restructuring.

The second is indexes. The only indexes are on primary keys. Adding one on `likes.post_id` or `likes.user_id` gives the planner a cheap way into the event table. Combined with a filter on a single post or user, that should flip the plan to a nested loop with index lookups.

The third is how many rows match. Joining every like to every post means most rows qualify, and scanning everything is efficient when everything is needed. A query that needs a handful of rows out of millions is where an index-driven nested loop pays off. If both sides were large and indexed on the join key, a merge join could beat both.

Before tuning anything, I would look at what the plan assumes about the data and ask what happens when those assumptions stop holding.
