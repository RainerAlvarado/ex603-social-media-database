-- ============================================================
-- EX603 Assignment 5, Task 5.1: Connect producers to their data
-- Theme: Social Media   Database: ex603_data (provided social.sql)
-- Roles: actor = users, producer = posts, event = likes (reactions),
--        catalog = hashtags, junction = post_hashtags
-- Producers flagged in Assignment 4: Post_02 (3 of 16 reactions
--   removed as spam, 18.8%) and Post_03 (2 of 13, 15.4%).
--   Post_04 (1 of 6, 16.7%) was put on a watch list, not investigated.
-- Failure (carried over): reaction_status = 'removed'
--   AND removal_reason = 'Spam detected'
-- ============================================================

-- 5.1-1  Who are the people behind the events? For every reaction,
--        show the user who reacted (actor), the post they reacted to
--        (producer), and when it happened.
--        Requirement: a three-table join (users -> likes -> posts)
--        showing actor, producer, and event date and time.
-- Finding: 200 rows, one per reaction. Every like matched a user and a
--          post, as the NOT NULL foreign keys guarantee, so the inner
--          joins drop nothing on the event side.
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

-- 5.1-2  Do the flagged producers share catalog tags? Walk from posts
--        through the post_hashtags junction table to hashtags, and list
--        the tags on each producer from Assignment 4.
--        Requirement: connect producer to catalog through the junction.
-- Finding: Post_02 is tagged travel, tech, fitness. Post_03 is tagged
--          food, tech. Post_04 is tagged travel, food, music. The one
--          tag the two investigated posts share is tech.
SELECT
  p.post_title,
  h.hashtag_name,
  ph.tagged_on
FROM posts p
  INNER JOIN post_hashtags ph ON p.post_id = ph.post_id
  INNER JOIN hashtags h       ON ph.hashtag_id = h.hashtag_id
WHERE p.post_title IN ('Post_02', 'Post_03', 'Post_04')
ORDER BY p.post_title, h.hashtag_name;

-- 5.1-2b  Which producers carry the shared catalog tag (tech), and how
--         do their spam rates compare? The reaction counts come from a
--         subquery per post so the tag join cannot multiply the rows.
--         Requirement: return the producers associated with the
--         catalog tag.
-- Finding: five posts are tagged tech: Post_02, Post_03, Post_05,
--          Post_10 and Post_11. Post_05 (0 of 18) and Post_10 (0 of 19)
--          are tagged tech and have no spam at all, so the tag alone
--          does not explain the failures on Post_02 and Post_03.
SELECT
  p.post_title,
  h.hashtag_name,
  (SELECT COUNT(*) FROM likes l
    WHERE l.post_id = p.post_id)                         AS reactions,
  (SELECT COUNT(*) FROM likes l
    WHERE l.post_id = p.post_id
      AND l.reaction_status = 'removed'
      AND l.removal_reason  = 'Spam detected')           AS spam_removals
FROM posts p
  INNER JOIN post_hashtags ph ON p.post_id = ph.post_id
  INNER JOIN hashtags h       ON ph.hashtag_id = h.hashtag_id
WHERE h.hashtag_name = 'tech'
ORDER BY spam_removals DESC, p.post_title;

-- 5.1-3  How do producers compare with one another? Self join posts to
--        posts: pair each flagged producer with every other post from
--        the same author country, and put their activity side by side.
--        Requirement: a self join on the producer table.
-- Finding: Post_02 (Vietnam) has two peers. Post_11 has the same volume
--          (16 reactions) but 1 spam removal to Post_02's 3; Post_06 has
--          more volume (21) and also 1. Post_03 (Brazil) has three peers
--          with 11 to 18 reactions and 0 to 1 spam removals each. Peers
--          with the same or higher activity fail less, so volume does not
--          explain the flagged posts. The one difference that stands out
--          is visibility: Post_03 is the only hidden post in its group.
WITH post_activity AS (
  SELECT
    post_id,
    COUNT(*) AS reactions,
    COUNT(*) FILTER (WHERE reaction_status = 'removed'
                       AND removal_reason  = 'Spam detected') AS spam_removals
  FROM likes
  GROUP BY post_id
)
SELECT
  flagged.post_title                 AS flagged_post,
  flagged.author_country,
  flagged.is_visible                 AS flagged_visible,
  fa.reactions                       AS flagged_reactions,
  fa.spam_removals                   AS flagged_spam,
  peer.post_title                    AS peer_post,
  peer.is_visible                    AS peer_visible,
  COALESCE(pa.reactions, 0)          AS peer_reactions,
  COALESCE(pa.spam_removals, 0)      AS peer_spam
FROM posts flagged
  INNER JOIN posts peer        ON  flagged.author_country = peer.author_country
                               AND flagged.post_id <> peer.post_id
  INNER JOIN post_activity fa  ON  fa.post_id = flagged.post_id
  LEFT  JOIN post_activity pa  ON  pa.post_id = peer.post_id
WHERE flagged.post_title IN ('Post_02', 'Post_03')
ORDER BY flagged.post_title, peer.post_title;
