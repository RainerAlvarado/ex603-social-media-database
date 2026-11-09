-- ============================================================
-- EX603 Assignment 5, Task 5.3: Join performance and execution plans
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- ============================================================

-- ---------- Part A: CROSS JOIN ----------

-- 5.3-A1  How many rows are in each of the two small source tables?
--         Requirement: count the rows in each source table.
-- Finding: posts has 15 rows, hashtags has 5.
SELECT 'posts' AS source_table, COUNT(*) AS row_count FROM posts
UNION ALL
SELECT 'hashtags', COUNT(*) FROM hashtags;

-- 5.3-A2  Every possible (post, hashtag) pairing. There is no join
--         condition: each post is paired with each hashtag.
--         Requirement: a CROSS JOIN between two small tables.
-- Finding: 75 rows, each post listed once per hashtag.
SELECT
  p.post_title,
  h.hashtag_name
FROM posts p
  CROSS JOIN hashtags h
ORDER BY p.post_title, h.hashtag_name;

-- 5.3-A3  Does the CROSS JOIN row count equal the product of the two
--         source counts? Source counts and result count in one row so
--         the multiplication can be checked.
--         Requirement: show the result matches the multiplication.
-- Finding: 15 x 5 = 75, and the CROSS JOIN returns 75 rows.
SELECT
  (SELECT COUNT(*) FROM posts)                          AS posts_rows,
  (SELECT COUNT(*) FROM hashtags)                       AS hashtags_rows,
  (SELECT COUNT(*) FROM posts) * (SELECT COUNT(*) FROM hashtags)
                                                        AS expected_product,
  (SELECT COUNT(*) FROM posts p CROSS JOIN hashtags h)  AS cross_join_rows;

-- 5.3-A4  A useful Cartesian product: use the 75-pair grid as a
--         scaffold and LEFT JOIN the real tags onto it, so every
--         post/hashtag pair appears, tagged or not.
--         Requirement: when a Cartesian product is useful.
-- Finding: 25 of the 75 pairs are real tags (the 25 rows of
--          post_hashtags) and 50 are untagged. A tagging-coverage
--          report or a "suggest a hashtag" feature needs the untagged
--          pairs, which no ordinary join can produce, because they do
--          not exist as rows anywhere.
SELECT
  CASE WHEN ph.post_id IS NULL THEN 'not tagged' ELSE 'tagged' END AS pair_status,
  COUNT(*) AS pairs
FROM posts p
  CROSS JOIN hashtags h
  LEFT JOIN post_hashtags ph ON  ph.post_id    = p.post_id
                             AND ph.hashtag_id = h.hashtag_id
GROUP BY 1
ORDER BY 1;

-- ---------- Part B: execution plan for the Task 5.1 three-table join ----------

-- 5.3-B1  How does PostgreSQL plan to run the 5.1-1 query
--         (users -> likes -> posts)?
--         Requirement: EXPLAIN on the three-table join from Task 5.1.
-- Plan (PostgreSQL 18, after ANALYZE collected statistics):
--   Sort (Sort Key: l.liked_at)
--     -> Hash Join  (Hash Cond: l.post_id = p.post_id)
--          -> Hash Join  (Hash Cond: l.user_id = u.user_id)
--               -> Seq Scan on likes l        (rows=200)
--               -> Hash -> Seq Scan on users u (rows=30)
--          -> Hash -> Seq Scan on posts p      (rows=15)
-- Reading: two hash joins. PostgreSQL builds an in-memory hash table on
--   the small side of each join (users, then posts) and streams likes
--   through them. Every table is read with a Seq Scan: the only
--   indexes are on primary keys, there is none on likes.user_id or
--   likes.post_id, and the tables are so small that reading them
--   whole is cheaper than any index lookup.
-- As the data grows: users and posts stay small enough to hash in
--   memory, but likes is the high-volume table. The Seq Scan on likes
--   and the final Sort over every row grow with it, so they become the
--   expensive part first. At millions of likes the sort can spill to
--   disk, and a report that filters to one post or one user would want
--   an index on likes.post_id or likes.user_id, so PostgreSQL can switch
--   to a nested loop with index lookups instead of reading every row.
-- Note: if the estimates show rows=100 / 130 / 170 instead of
--   30 / 15 / 200, statistics have not been collected yet. Run
--   ANALYZE users, posts, likes; and EXPLAIN again.
EXPLAIN
SELECT
  u.user_name        AS actor,
  p.post_title       AS producer,
  l.liked_at         AS event_time,
  l.reaction_status,
  l.removal_reason
FROM likes l
  INNER JOIN users u ON l.user_id = u.user_id
  INNER JOIN posts p ON l.post_id = p.post_id
ORDER BY l.liked_at;

-- 5.3-B2  The same query with EXPLAIN ANALYZE, which actually runs it
--         and reports real row counts, memory and timings next to the
--         estimates. Safe here because it is a read-only SELECT.
--         Requirement: measure actual execution behavior.
-- Finding: same plan shape. Actual rows 200 / 30 / 15 match the table
--          sizes. Each hash table uses about 10 kB in 1 batch (nothing
--          spills to disk), the sort is an in-memory quicksort, and
--          execution takes under 1 ms.
EXPLAIN ANALYZE
SELECT
  u.user_name        AS actor,
  p.post_title       AS producer,
  l.liked_at         AS event_time,
  l.reaction_status,
  l.removal_reason
FROM likes l
  INNER JOIN users u ON l.user_id = u.user_id
  INNER JOIN posts p ON l.post_id = p.post_id
ORDER BY l.liked_at;
