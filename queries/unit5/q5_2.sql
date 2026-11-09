-- ============================================================
-- EX603 Assignment 5, Task 5.2: Find records that joins may exclude
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- Relationship examined: posts (producer) to likes (event)
-- ============================================================

-- ---------- Part A: INNER JOIN vs LEFT JOIN ----------

-- 5.2-A1  Every producer and how many events it has, including
--         producers that have never had one.
--         Requirement: LEFT JOIN returning all producers.
-- Finding: 15 rows, one per post. Post_14 and Post_15 appear with 0
--          reactions. COUNT(l.like_id) gives 0 for them; COUNT(*)
--          would wrongly give 1 (the NULL-padded row).
SELECT
  p.post_id,
  p.post_title,
  COUNT(l.like_id) AS reactions
FROM posts p
  LEFT JOIN likes l ON p.post_id = l.post_id
GROUP BY p.post_id, p.post_title
ORDER BY p.post_id;

-- 5.2-A2  The same question written with INNER JOIN.
--         Requirement: equivalent query using INNER JOIN.
-- Finding: 13 rows. Post_14 and Post_15 are gone without any error,
--          because INNER JOIN only returns posts that have a match.
SELECT
  p.post_id,
  p.post_title,
  COUNT(l.like_id) AS reactions
FROM posts p
  INNER JOIN likes l ON p.post_id = l.post_id
GROUP BY p.post_id, p.post_title
ORDER BY p.post_id;

-- 5.2-A3  How many producers does the inner join exclude? Counted on
--         the unique post_id so a post with many likes counts once.
--         Requirement: count of producers excluded by the inner join.
-- Finding: LEFT JOIN 15, INNER JOIN 13, excluded 2.
SELECT
  (SELECT COUNT(DISTINCT p.post_id)
     FROM posts p LEFT JOIN likes l ON p.post_id = l.post_id)   AS producers_left_join,
  (SELECT COUNT(DISTINCT p.post_id)
     FROM posts p INNER JOIN likes l ON p.post_id = l.post_id)  AS producers_inner_join,
  (SELECT COUNT(DISTINCT p.post_id)
     FROM posts p LEFT JOIN likes l ON p.post_id = l.post_id)
  -
  (SELECT COUNT(DISTINCT p.post_id)
     FROM posts p INNER JOIN likes l ON p.post_id = l.post_id)  AS producers_excluded;

-- ---------- Part B: RIGHT JOIN and FULL OUTER JOIN ----------

-- 5.2-B1  The LEFT JOIN from A1 rewritten as a RIGHT JOIN: likes on the
--         left, posts on the right, so posts is still the preserved side.
--         Requirement: RIGHT JOIN returning the same records as A1.
-- Finding: 15 rows, identical to A1, including Post_14 and Post_15 at 0.
SELECT
  p.post_id,
  p.post_title,
  COUNT(l.like_id) AS reactions
FROM likes l
  RIGHT JOIN posts p ON l.post_id = p.post_id
GROUP BY p.post_id, p.post_title
ORDER BY p.post_id;

-- 5.2-B2  Verify, rather than assume, that A1 and B1 match: rows in one
--         result that are missing from the other, in both directions.
--         Requirement: confirm the LEFT and RIGHT results match.
-- Finding: 0 rows. Neither result contains a row the other lacks, and
--          both have 15 rows, so they are the same result set.
(
  SELECT 'in LEFT only' AS difference, p.post_id, p.post_title, COUNT(l.like_id) AS reactions
  FROM posts p LEFT JOIN likes l ON p.post_id = l.post_id
  GROUP BY p.post_id, p.post_title
  EXCEPT
  SELECT 'in LEFT only', p.post_id, p.post_title, COUNT(l.like_id)
  FROM likes l RIGHT JOIN posts p ON l.post_id = p.post_id
  GROUP BY p.post_id, p.post_title
)
UNION ALL
(
  SELECT 'in RIGHT only', p.post_id, p.post_title, COUNT(l.like_id)
  FROM likes l RIGHT JOIN posts p ON l.post_id = p.post_id
  GROUP BY p.post_id, p.post_title
  EXCEPT
  SELECT 'in RIGHT only', p.post_id, p.post_title, COUNT(l.like_id)
  FROM posts p LEFT JOIN likes l ON p.post_id = l.post_id
  GROUP BY p.post_id, p.post_title
);

-- 5.2-B3  FULL OUTER JOIN: keep matched rows plus unmatched rows from
--         BOTH sides, then label each row by where it came from.
--         Requirement: FULL OUTER JOIN with matched and unmatched rows.
-- Finding: 200 matched rows and 2 post-only rows (Post_14, Post_15).
--          No 'event with no producer' group appears, so there are
--          0 like-only rows. A like-only row would be a reaction pointing
--          at a post that does not exist. The foreign key on
--          likes.post_id prevents that here, and the FULL OUTER JOIN is
--          the query that proves it rather than assuming it.
SELECT
  CASE
    WHEN p.post_id IS NULL THEN 'event with no producer'
    WHEN l.like_id IS NULL THEN 'producer with no events'
    ELSE 'matched'
  END                        AS match_status,
  COUNT(*)                   AS row_count,
  STRING_AGG(DISTINCT p.post_title, ', ')
    FILTER (WHERE l.like_id IS NULL) AS unmatched_producers
FROM posts p
  FULL OUTER JOIN likes l ON p.post_id = l.post_id
GROUP BY 1
ORDER BY 1;

-- ---------- Part C: producers with no events, two approaches ----------

-- 5.2-C1  Which producers have never had an event? NOT EXISTS keeps a
--         post when the correlated subquery finds no like for it.
--         Requirement: anti-join using NOT EXISTS.
-- Finding: 2 rows, Post_14 and Post_15.
SELECT
  p.post_id,
  p.post_title
FROM posts p
WHERE NOT EXISTS (
  SELECT 1
  FROM likes l
  WHERE l.post_id = p.post_id
)
ORDER BY p.post_id;

-- 5.2-C2  The same question with EXCEPT: every post_id minus every
--         post_id that appears in likes.
--         Requirement: anti-join using EXCEPT.
-- Finding: 2 rows, post_id 14 and 15. EXCEPT compares only the
--          columns it is given, so the title is not available here
--          without joining back to posts.
SELECT post_id FROM posts
EXCEPT
SELECT post_id FROM likes
ORDER BY post_id;

-- 5.2-C3  Confirm C1 and C2 identify the same producers: compare the
--         two id sets in both directions.
--         Requirement: run both approaches and compare their results.
-- Finding: 0 rows. The two approaches return the same producers.
(
  SELECT p.post_id FROM posts p
  WHERE NOT EXISTS (SELECT 1 FROM likes l WHERE l.post_id = p.post_id)
  EXCEPT
  (SELECT post_id FROM posts EXCEPT SELECT post_id FROM likes)
)
UNION ALL
(
  (SELECT post_id FROM posts EXCEPT SELECT post_id FROM likes)
  EXCEPT
  SELECT p.post_id FROM posts p
  WHERE NOT EXISTS (SELECT 1 FROM likes l WHERE l.post_id = p.post_id)
);

-- 5.2-C4  Follow-up: what does the posts table itself say about these
--         two producers? Compare the stored like_count with the number
--         of like events actually recorded.
--         Requirement: distinguish what the data shows from what needs
--         further investigation.
-- Finding: both posts are visible, posted in 2022, have no hashtags,
--          and claim 129 and 84 likes in posts.like_count while likes
--          holds 0 events for either. The data shows the mismatch; it
--          does not show why (events never recorded, events deleted, or
--          a counter that is wrong). That needs investigation upstream.
SELECT
  p.post_id,
  p.post_title,
  p.is_visible,
  p.posted_on,
  p.like_count                    AS stored_like_count,
  COUNT(l.like_id)                AS recorded_like_events,
  COUNT(DISTINCT ph.hashtag_id)   AS hashtags
FROM posts p
  LEFT JOIN likes l          ON p.post_id = l.post_id
  LEFT JOIN post_hashtags ph ON p.post_id = ph.post_id
WHERE NOT EXISTS (SELECT 1 FROM likes x WHERE x.post_id = p.post_id)
GROUP BY p.post_id, p.post_title, p.is_visible, p.posted_on, p.like_count
ORDER BY p.post_id;
