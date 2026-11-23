-- ============================================================
-- EX603 Assignment 6, Task 6.2: Compare each row to its neighbors
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- Roles: actor = users, producer = posts, event = likes (reactions)
-- Metric (carried over): likes.dwell_ms
-- Failure (carried over): reaction_status = 'removed'
--   AND removal_reason = 'Spam detected'
-- ============================================================

-- 6.2-A  Is a producer's metric going up or down over time, not just
--        high or low overall? For each reaction, show the dwell time
--        of the previous and the next reaction on the same post, in
--        time order, and the change from the previous one.
--        Requirement: LAG() and LEAD() partitioned by producer and
--        ordered by timestamp, a delta column (current minus
--        previous), and a final output filtered to one producer.
--        The window functions run in the CTE over every post; the
--        outer WHERE then keeps Post_02, the producer with the highest
--        spam rate in Assignment 4.
-- Finding: 16 rows for Post_02. The first row has no previous value
--          and the last has no next value, so LAG and LEAD return
--          NULL there. There is no steady trend up or down. The
--          largest swings are +27,980 ms on 2023-05-04 and -32,590 ms
--          on the next reaction, 2023-06-03. The four removed
--          reactions are stored with dwell_ms = 0, so a removal shows
--          as a drop of the full previous value (-15,210 ms on
--          2023-01-27, -20,290 ms on 2023-12-17).
WITH neighbors AS (
  SELECT
    p.post_title,
    l.like_id,
    l.liked_at,
    l.reaction_status,
    LAG(l.dwell_ms)  OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS prev_dwell_ms,
    l.dwell_ms,
    LEAD(l.dwell_ms) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS next_dwell_ms,
    l.dwell_ms
      - LAG(l.dwell_ms) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS delta_from_prev
  FROM likes l
    INNER JOIN posts p ON l.post_id = p.post_id
)
SELECT *
FROM neighbors
WHERE post_title = 'Post_02'
ORDER BY liked_at;

-- 6.2-B  How is the platform doing over time, both in total and on a
--        recent average? Walk through all reactions in time order and
--        keep a running total of spam removals, measured against a
--        target, and a moving spam rate over the most recent reactions.
--        Requirement: SUM(...) OVER (ORDER BY ... ROWS BETWEEN
--        UNBOUNDED PRECEDING AND CURRENT ROW) for a running total,
--        AVG(...) OVER (... ROWS BETWEEN n PRECEDING AND CURRENT ROW)
--        for a moving average, and a stated target.
--        Target: no more than 10 spam removals in 2023, which is 5% of
--        the 200 reactions. pct_of_target shows how close the running
--        total gets.
--        Moving average: 29 PRECEDING AND CURRENT ROW is a 30-reaction
--        window. The first 29 rows do not have 30 reactions behind
--        them yet, so the rate is left NULL there instead of showing
--        an average over a handful of rows. ROWS counts rows, not
--        days, so window_span_days shows how much calendar time each
--        window really covers.
--        ROWS versus RANGE: ROWS counts physical rows, so two rows
--        with the same ORDER BY value still get different running
--        totals. RANGE treats rows with the same ORDER BY value as
--        peers and includes all of them, so tied rows show the same
--        total. Every liked_at here is unique (200 distinct values),
--        so both would agree in this query; they would differ if I
--        ordered by the date alone.
-- Finding: 200 rows. The running total reaches the target of 10 on
--          2023-09-04 and finishes the year at 12, which is 120% of
--          the target. The moving spam rate never goes above 10.00%
--          (3 of the last 30 reactions), which it touches in May, June
--          and September. It then falls to 0.00% from 2023-10-17
--          through 2023-12-13 and ends the year at 6.67% after two
--          removals in December. A full 30-reaction window covers
--          between 38 and 72 days.
WITH events AS (
  SELECT
    like_id,
    liked_at,
    CASE WHEN reaction_status = 'removed'
          AND removal_reason = 'Spam detected' THEN 1 ELSE 0 END AS is_spam
  FROM likes
)
SELECT
  like_id,
  liked_at,
  is_spam,
  SUM(is_spam) OVER (ORDER BY liked_at
                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)
    AS running_spam_total,
  10 AS spam_target,
  ROUND(100.0 * SUM(is_spam) OVER (ORDER BY liked_at
                     ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) / 10, 0)
    AS pct_of_target,
  CASE WHEN COUNT(*) OVER (ORDER BY liked_at
                     ROWS BETWEEN 29 PRECEDING AND CURRENT ROW) = 30
       THEN ROUND(100.0 * AVG(is_spam) OVER (ORDER BY liked_at
                     ROWS BETWEEN 29 PRECEDING AND CURRENT ROW), 2)
  END AS spam_rate_last_30_pct,
  liked_at::date - MIN(liked_at::date) OVER (ORDER BY liked_at
                     ROWS BETWEEN 29 PRECEDING AND CURRENT ROW)
    AS window_span_days
FROM events
ORDER BY liked_at;

-- 6.2-C  Where does the series stop? Find the posts that went quiet
--        for a long stretch and then received reactions again.
--        Requirement: LAG() comparing adjacent rows, a CTE that
--        computes the gap, and a WHERE in the outer query that keeps
--        only the gaps. The filter has to be in the outer query
--        because a window function runs after WHERE and HAVING.
--        A gap here is 60 or more days between two consecutive
--        reactions on the same post.
-- Finding: 11 gaps across 9 of the 13 posts that have reactions. The
--          longest is Post_09, which had no reactions for 113 days
--          between 2023-01-05 and 2023-04-28. Post_01 and Post_03 each
--          went quiet twice. For scale, the typical wait between two
--          reactions on the same post is 17 days (median) and 22.1
--          days on average, so a gap of 60 days or more is rare (11 of
--          187) but not confined to one post.
WITH gaps AS (
  SELECT
    p.post_title,
    p.is_visible,
    LAG(l.liked_at) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS last_reaction_before_gap,
    l.liked_at                                                        AS first_reaction_after_gap,
    l.liked_at::date
      - LAG(l.liked_at::date) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS gap_days
  FROM likes l
    INNER JOIN posts p ON l.post_id = p.post_id
)
SELECT *
FROM gaps
WHERE gap_days >= 60
ORDER BY gap_days DESC;

-- 6.2-C2  Did the producer leave, or did the data lose them? For each
--         gap found above, count the reactions the platform recorded
--         on other posts while this post was silent, and compare the
--         post's logged reactions with its stored like_count.
--         Requirement: supports write-up question 4 (what a gap means
--         and how I know). Not a listed query requirement.
-- Finding: 11 rows. The reaction log kept running through every gap:
--          between 23 and 61 reactions were recorded on other posts
--          during each one (61 during Post_09's 113 days). The log is
--          also thin next to the stored totals: Post_09 has 14 logged
--          reactions and a like_count of 381.
WITH gaps AS (
  SELECT
    l.post_id,
    LAG(l.liked_at) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS gap_start,
    l.liked_at                                                        AS gap_end,
    l.liked_at::date
      - LAG(l.liked_at::date) OVER (PARTITION BY l.post_id ORDER BY l.liked_at) AS gap_days
  FROM likes l
)
SELECT
  p.post_title,
  g.gap_days,
  (SELECT COUNT(*)
     FROM likes o
    WHERE o.post_id <> g.post_id
      AND o.liked_at > g.gap_start
      AND o.liked_at < g.gap_end)                                AS reactions_elsewhere_during_gap,
  (SELECT COUNT(*) FROM likes t WHERE t.post_id = g.post_id)     AS logged_reactions,
  p.like_count                                                   AS stored_like_count
FROM gaps g
  INNER JOIN posts p ON g.post_id = p.post_id
WHERE g.gap_days >= 60
ORDER BY g.gap_days DESC;

-- 6.2-C3  Was there ever a stretch when the whole platform recorded
--         nothing? Measure the days between consecutive reactions
--         across all posts and keep the longest.
--         Requirement: supports write-up question 4. Not a listed
--         query requirement.
-- Finding: 1 row. The longest platform-wide quiet stretch in 2023 is
--          10 days, so no gap on a single post lines up with an outage
--          of the reaction log.
WITH platform_gaps AS (
  SELECT
    liked_at::date
      - LAG(liked_at::date) OVER (ORDER BY liked_at) AS days_since_prev_reaction
  FROM likes
)
SELECT MAX(days_since_prev_reaction) AS longest_platform_gap_days
FROM platform_gaps;
