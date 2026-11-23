-- ============================================================
-- EX603 Assignment 6, Task 6.1: Compute across a window without collapsing
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- Roles: actor = users, producer = posts, event = likes (reactions)
-- Metric (carried over): likes.dwell_ms, the time a user spent on the
--   post before reacting.
-- Failure (carried over): reaction_status = 'removed'
--   AND removal_reason = 'Spam detected'
-- ============================================================

-- 6.1-1  Is an event unusual for its own producer? Return every
--        reaction with its post's average dwell time on the same row,
--        and how far the reaction sits from that average.
--        Requirement: AVG(...) OVER (PARTITION BY ...), every event
--        kept.
-- Finding: 200 rows, one per reaction, each carrying its own post's
--          average. Every removed reaction has dwell_ms = 0, so each
--          one sits a full post average below its post (for example
--          -17,021.88 ms for the removals on Post_02). The largest
--          positive gap is like_id 43 on Post_04, 51,373.33 ms above
--          that post's average of 19,486.67 ms.
SELECT
  p.post_title,
  l.like_id,
  l.liked_at,
  l.reaction_status,
  l.dwell_ms,
  ROUND(AVG(l.dwell_ms) OVER (PARTITION BY l.post_id), 2) AS post_avg_dwell_ms,
  ROUND(l.dwell_ms - AVG(l.dwell_ms) OVER (PARTITION BY l.post_id), 2)
    AS diff_from_post_avg
FROM likes l
  INNER JOIN posts p ON l.post_id = p.post_id
ORDER BY p.post_title, l.liked_at;

-- 6.1-1b  The GROUP BY version of the same question: what is the
--         average dwell time per post?
--         Requirement: write the GROUP BY version and compare the row
--         counts and what is lost.
-- Finding: 13 rows, one per post that has reactions, against 200 rows
--          above. The averages are identical, but the individual
--          reactions are gone: like_id, liked_at, reaction_status and
--          the reaction's own dwell_ms cannot be shown, so no reaction
--          can be compared with its post.
SELECT
  p.post_title,
  COUNT(*)                  AS reactions,
  ROUND(AVG(l.dwell_ms), 2) AS post_avg_dwell_ms
FROM likes l
  INNER JOIN posts p ON l.post_id = p.post_id
GROUP BY p.post_title
ORDER BY p.post_title;

-- 6.1-2  Where does each producer stand on a leaderboard by number of
--        reactions, and how do the three ranking methods treat ties?
--        Requirement: ROW_NUMBER(), RANK() and DENSE_RANK() side by
--        side in one query, with at least one tie visible.
--        The LEFT JOIN keeps the two posts with no reactions, and
--        post_title is a tiebreak for ROW_NUMBER() only, so its order
--        is repeatable.
-- Finding: 15 rows. Post_05 and Post_07 tie on 18 reactions:
--          ROW_NUMBER gives them 4 and 5, RANK and DENSE_RANK give
--          both 4. After that tie RANK skips to 6 and DENSE_RANK
--          continues at 5. There are four ties in all (18, 16, 11 and
--          0 reactions). By the last row ROW_NUMBER is 15, RANK is 14
--          and DENSE_RANK is 11.
SELECT
  p.post_title,
  COUNT(l.like_id) AS reactions,
  ROW_NUMBER() OVER (ORDER BY COUNT(l.like_id) DESC, p.post_title) AS row_number_rank,
  RANK()       OVER (ORDER BY COUNT(l.like_id) DESC)               AS rank_rank,
  DENSE_RANK() OVER (ORDER BY COUNT(l.like_id) DESC)               AS dense_rank_rank
FROM posts p
  LEFT JOIN likes l ON p.post_id = l.post_id
GROUP BY p.post_id, p.post_title
ORDER BY reactions DESC, p.post_title;

-- 6.1-3  Which activity band does each producer fall into when the 15
--        posts are split into four groups by number of reactions?
--        Requirement: NTILE(4), and look at tied producers that land
--        on both sides of a group boundary.
--        Fifteen rows do not divide evenly by four, so the bands hold
--        4, 4, 4 and 3 posts.
-- Finding: the boundary between band 1 and band 2 falls inside a tie.
--          Post_05 and Post_07 both have 18 reactions, but Post_05 is
--          in band 1 and Post_07 is in band 2. NTILE counts rows, not
--          values, so only the post_title tiebreak separates them.
--          The other ties (16, 11 and 0) stay inside one band.
SELECT
  p.post_title,
  COUNT(l.like_id) AS reactions,
  NTILE(4) OVER (ORDER BY COUNT(l.like_id) DESC, p.post_title) AS activity_band
FROM posts p
  LEFT JOIN likes l ON p.post_id = l.post_id
GROUP BY p.post_id, p.post_title
ORDER BY reactions DESC, p.post_title;
