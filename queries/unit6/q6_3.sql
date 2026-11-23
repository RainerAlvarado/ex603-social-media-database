-- ============================================================
-- EX603 Assignment 6, Task 6.3: Build the reporting patterns
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- Roles: actor = users, producer = posts, event = likes (reactions)
-- Metric (carried over): likes.dwell_ms
-- Failure (carried over): reaction_status = 'removed'
--   AND removal_reason = 'Spam detected'
-- ============================================================

-- 6.3-A  What are the three most engaged reactions on each post? Return
--        the top three reactions by dwell time for every producer,
--        with the post's best dwell time on each row for comparison.
--        Requirement: a ranking window function partitioned by
--        producer, a CTE filtered to rank <= 3, and FIRST_VALUE().
--        FIRST_VALUE() with ORDER BY dwell_ms DESC returns the highest
--        dwell time in the partition. It is safe with the default
--        frame because the first row of the partition is always inside
--        the frame; LAST_VALUE() would need ROWS BETWEEN UNBOUNDED
--        PRECEDING AND UNBOUNDED FOLLOWING to see the true last row.
--        Ties at third place: I use RANK(), so if two reactions tie
--        for third, both are returned and a post can show four rows.
--        ROW_NUMBER() would cut one of two equal reactions with no
--        reason to prefer either, and DENSE_RANK() could return far
--        more than three rows when ties sit higher up. In this dataset
--        no two reactions on the same post share a dwell time, so
--        every post returns exactly three rows.
-- Finding: 39 rows, three for each of the 13 posts that have
--          reactions. Post_14 and Post_15 have no reactions and do not
--          appear. The single highest dwell time is 70,860 ms on
--          Post_04. No removed reaction appears, because removals are
--          stored with dwell_ms = 0.
WITH ranked AS (
  SELECT
    p.post_title,
    l.like_id,
    l.liked_at,
    l.reaction_status,
    l.dwell_ms,
    RANK() OVER (PARTITION BY l.post_id ORDER BY l.dwell_ms DESC) AS dwell_rank,
    FIRST_VALUE(l.dwell_ms) OVER (PARTITION BY l.post_id ORDER BY l.dwell_ms DESC)
      AS post_top_dwell_ms
  FROM likes l
    INNER JOIN posts p ON l.post_id = p.post_id
)
SELECT
  post_title,
  dwell_rank,
  like_id,
  liked_at,
  reaction_status,
  dwell_ms,
  post_top_dwell_ms,
  post_top_dwell_ms - dwell_ms AS gap_to_top_ms
FROM ranked
WHERE dwell_rank <= 3
ORDER BY post_title, dwell_rank;

-- 6.3-B  Is the platform getting better or worse each month? Group the
--        reactions by calendar month, count the spam removals, and
--        compare each month with the month before.
--        Requirement: DATE_TRUNC('month', ...), LAG() over the monthly
--        series, a percent-change column that avoids division by zero
--        with NULLIF, and a check for missing months.
--        NULLIF matters here: four months have zero spam removals, so
--        the month after each one would divide by zero. NULLIF turns
--        that zero into NULL and the percent change is left blank.
--        Missing-month check: LAG counts rows, so if a month had no
--        reactions it would have no row and LAG would compare against
--        the wrong month. prev_is_prior_month is true only when the
--        previous row really is the calendar month before.
-- Finding: 12 rows, January to December 2023, and no month is
--          missing (prev_is_prior_month is true on all 11 rows that
--          have a previous month). Spam removals stay between 0 and 2
--          every month, with no steady direction: 7 removals in
--          January to June (101 reactions) and 5 in July to December
--          (99 reactions). October and November had none, then
--          December returned to 2 (12.50% of its 16 reactions). With
--          counts this small the percent change swings between -100%
--          and blank, and it is blank in March, May, November and
--          December because the month before had zero removals.
WITH monthly AS (
  SELECT
    DATE_TRUNC('month', liked_at)::date AS month_start,
    COUNT(*)                            AS reactions,
    COUNT(*) FILTER (WHERE reaction_status = 'removed'
                       AND removal_reason = 'Spam detected') AS spam_removed
  FROM likes
  GROUP BY DATE_TRUNC('month', liked_at)
)
SELECT
  month_start,
  reactions,
  spam_removed,
  ROUND(100.0 * spam_removed / reactions, 2)         AS spam_rate_pct,
  LAG(spam_removed) OVER (ORDER BY month_start)      AS prev_spam_removed,
  spam_removed - LAG(spam_removed) OVER (ORDER BY month_start) AS spam_change,
  ROUND(100.0 * (spam_removed - LAG(spam_removed) OVER (ORDER BY month_start))
        / NULLIF(LAG(spam_removed) OVER (ORDER BY month_start), 0), 1)
    AS spam_pct_change,
  ROUND(100.0 * (reactions - LAG(reactions) OVER (ORDER BY month_start))
        / NULLIF(LAG(reactions) OVER (ORDER BY month_start), 0), 1)
    AS reactions_pct_change,
  month_start = LAG(month_start) OVER (ORDER BY month_start) + INTERVAL '1 month'
    AS prev_is_prior_month
FROM monthly
ORDER BY month_start;
