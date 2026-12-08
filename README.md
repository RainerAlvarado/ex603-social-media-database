# MLB Fan Social Platform Database

A relational database and SQL analysis of a social platform where Major League Baseball fans post, react, and tag content, built to find out how often reactions are removed as spam, which posts are behind it, and whether it is getting better or worse.

**Theme:** Social Media — Major League Baseball  
**Author:** [RainerAlvarado](https://github.com/RainerAlvarado)  
**Course:** EX603 Data and Algorithms for Scalable Systems, Boston University  
**Status:** Complete. Schema design (Units 1 and 2) and six units of SQL analysis, from filtering through window functions.

**Contents:** [The domain](#the-domain) · [Database overview](#database-overview) · [Query catalogue](#query-catalogue) · [Technical highlights](#technical-highlights) · [Findings and recommendations](#findings-and-recommendations) · [Limitations and future improvements](#limitations-and-future-improvements) · [Video presentation](#video-presentation) · [How to run it](#how-to-run-it)

## The domain

This platform gives baseball fans a place to share reactions to games, discuss teams and players, and find posts about topics that interest them. Each registered user has a unique display name and can write posts with a title and a body of up to 280 characters. Users can like a post once and attach optional hashtags such as `#OpeningDay` or `#RedSox` to their own posts. The database models these activities through five relations: `users`, `posts`, `likes`, `hashtags`, and `post_hashtags`.

The platform needs to answer practical questions about its content and connections. Which posts did a particular user write? Which active posts use a selected hashtag? Which posts are shorter than a given character limit? Who liked a post, and which posts has a user liked? It must also identify posts with no likes or hashtags without dropping them from results simply because those connections are missing.

From Unit 3 onward the project follows one business problem. A dashboard reported that about half of all reactions ended in a spam removal, and nobody believed it. The queries in this repository check that number, correct it, break it down by post, connect it to the users and hashtags involved, find the posts that the reports were leaving out, and finally answer the question leadership cared about most: is the platform getting better or worse, and what should the team do next quarter? Each unit adds one SQL technique and one piece of that answer.

## Database overview

The project contains two related databases. Units 1 and 2 are my own design for the platform. Units 3 to 6 run against the dataset the course provided in Unit 3, which uses the same roles with its own columns. All of the analysis in this repository is on the provided dataset.

### The dataset used for the analysis (provided in Unit 3)

The DDL and data are in one script, [`schema/social.sql`](schema/social.sql), loaded into a database named `ex603_data`. It was provided by the course and is generated data, not real users.

```mermaid
erDiagram
    users ||--o{ likes : "reacts"
    posts ||--o{ likes : "receives"
    posts ||--o{ post_hashtags : "is tagged"
    hashtags ||--o{ post_hashtags : "labels"
    posts ||--o{ post_media : "has"
    users |o--o{ users : "invited"

    users {
        int user_id PK
        varchar user_name
        date signup_date
        varchar country
        varchar email
        int invited_by FK
        boolean is_active
    }
    posts {
        int post_id PK
        varchar post_title
        date posted_on
        varchar author_country
        varchar slug
        int like_count
        boolean is_visible
    }
    likes {
        bigint like_id PK
        int user_id FK
        int post_id FK
        timestamp liked_at
        timestamp unliked_at
        varchar client_country
        numeric dwell_ms
        numeric scroll_depth
        numeric weight
        varchar reaction_status
        varchar removal_reason
    }
    hashtags {
        int hashtag_id PK
        varchar hashtag_name
        varchar hashtag_description
    }
    post_hashtags {
        int post_id PK, FK
        int hashtag_id PK, FK
        date tagged_on
    }
    post_media {
        int post_id PK, FK
        char media_code PK
    }
```

| Table | Role | Rows | Why it matters to the analysis |
|---|---|---|---|
| `likes` | Event | 200 | One row per reaction. Holds the timestamp (`liked_at`), the metric (`dwell_ms`), and the two columns that define a failure: `reaction_status` and `removal_reason`. Almost every query starts here. |
| `posts` | Producer | 15 | The thing reactions are attached to. Failure rates, rankings and gaps are all measured per post. `like_count` and `is_visible` are used to cross-check the reaction log. |
| `users` | Actor | 30 | Who reacted. Joined in Unit 5 to put names behind the reactions on the flagged posts. |
| `hashtags` | Catalog | 5 | Topic tags, used in Unit 5 to test whether the flagged posts share a topic. |
| `post_hashtags` | Junction | 25 | Links posts and hashtags (many-to-many). |
| `post_media` | Detail | 28 | Media attached to posts. Loaded, but not used in the analysis. |

Definitions used in every unit: a **failure** is a reaction with `reaction_status = 'removed' AND removal_reason = 'Spam detected'`. The **metric** is `likes.dwell_ms`, the time a user spent on the post before reacting. The **region** is `likes.client_country`.

### The original design (Units 1 and 2)

![Entity relationship diagram for the MLB Fan Social Platform](schema/erd.png)

This is the model I designed before the course dataset was provided. The diagram uses rectangles for entities, ovals for attributes, underlined primary keys, and diamonds for relationships. Editable sources: [Mermaid model](schema/erd.mmd) · [Arranged vector diagram](schema/erd.svg). The full DDL is in [`schema/schema.sql`](schema/schema.sql). It targets PostgreSQL 14+, runs top to bottom on an empty database, and can be re-run safely because it starts with a reset block.

Design decisions worth noticing:

- **Surrogate identity keys** (`INTEGER GENERATED ALWAYS AS IDENTITY`) on every entity, so references stay stable when names or text change. `post_hashtags` uses a composite primary key of its two foreign keys.
- **Case-insensitive uniqueness** for display names and hashtags, enforced with unique indexes on `LOWER(...)`, because a plain `UNIQUE` is case-sensitive.
- **`character_count` is a generated column** computed from `body`, so it can never drift out of sync with the text.
- **All foreign keys use `ON DELETE CASCADE`**: deleting an account removes its posts and likes, and deleting a post removes its likes and hashtag links.
- **Hashtag lifecycle triggers**: a hashtag must be attached to at least one post when its transaction commits, and it is removed automatically once no posts use it.

Constraint reasoning, including each `ON DELETE` choice and every `CHECK`, is in [`analysis/unit2.md`](analysis/unit2.md).

## Query catalogue

Every `.sql` file starts with a comment header stating the task it answers and the question it resolves in plain language, and each query carries a "Finding" line with the result it returned. Screenshots of each query with its output are in [`screenshots/`](screenshots/), named `u3_*.png` through `u6_*.png`.

### Unit 3: Interrogating the Data

Unit 3 audits a dashboard figure that claimed about half of all reactions end in a spam removal. The queries are in [`queries/unit3/`](queries/unit3/), and the plain-language finding is in [`analysis/unit3-finding.md`](analysis/unit3-finding.md).

These queries run against the **course-provided Social Media dataset** (`social.sql`, loaded into a database named `ex603_data`), not the schema in `schema/schema.sql`. The provided dataset uses the same five roles but has its own columns, such as `likes.reaction_status`, `likes.removal_reason`, and `posts.like_count`.

| File | What it does |
|---|---|
| [`q3_1.sql`](queries/unit3/q3_1.sql) | Explores the data: visible, well-liked posts; reaction statuses and removal reasons; range and list filters; pattern matching; missing values; computed columns with `CASE`. |
| [`q3_2.sql`](queries/unit3/q3_2.sql) | Reproduces and repairs two bugs: a filter that silently drops rows with no removal reason, and a `WHERE` clause that references an alias before it exists. |
| [`q3_3.sql`](queries/unit3/q3_3.sql) | Answers one question three ways (`IN` subquery, CTE, `EXISTS`), proves the results match row for row, and shows where `NOT IN` and `NOT EXISTS` stop agreeing. |

What the audit found:

- The dataset holds 200 reactions: 156 active, 10 flagged for review, and 34 removed.
- Only 12 of the 34 removals were for spam, so the real spam-removal rate is 6 percent, not about half.
- 166 reactions have no removal reason. A "not equal to" filter on that column leaves all of them out without an error, which is how a small slice of the data came to look like the whole.
- The repaired filter accounts for every row: 188 not removed as spam plus 12 spam equals 200.

Each query has a comment header stating the requirement it answers and the question it asks. Screenshots of every query with its output are in [`screenshots/`](screenshots/), in files named `u3_*.png`.

### Unit 4: From Rows to Insight

Unit 4 answers leadership's follow-up to the Unit 3 audit: what is the actual failure rate, and which producers contribute most to it? The queries are in [`queries/unit4/`](queries/unit4/), the write-ups and reflection in [`analysis/unit4.md`](analysis/unit4.md), and the plain-language breakdown for leadership in [`analysis/unit4-finding.md`](analysis/unit4-finding.md). Same `ex603_data` dataset as Unit 3. Metric: `likes.dwell_ms`. Failure: a reaction removed as spam. Region: `likes.client_country`.

| File | Query | Business question |
|---|---|---|
| [`q4_1.sql`](queries/unit4/q4_1.sql) | 4.1-1 Platform baseline | How many reactions are there, what are the total, average, min and max dwell times, and how many distinct users and posts are involved? |
| | 4.1-1b Zero-dwell follow-up | Why is the minimum dwell zero, and which reactions carry it? |
| | 4.1-2 Per producer | How many reactions and what average dwell does each post have, most active first? |
| | 4.1-3 Volume threshold | Which posts have enough reactions (at least 10) for a rate to be meaningful? |
| | 4.1-4 Region x post | For each region and post, how many reactions and what dwell statistics? |
| [`q4_2.sql`](queries/unit4/q4_2.sql) | 4.2-A Conditional aggregation | In one pass, how many reactions did each post get and how many were removed as spam? |
| | 4.2-B Subtotals and grand total | What are the per-region subtotals and the platform grand total, without detail rows? |
| | 4.2-C Two-step pipeline | What spam rate should a high-volume post be measured against, and which high-volume posts exceed it? |

What the analysis found:

- The platform-wide spam-removal rate is 12 of 200 reactions, 6 percent, confirmed by counting failures and totals in the same pass.
- Post_02 (3 of 16, 18.8 percent) and Post_03 (2 of 13, 15.4 percent) are the producers to investigate. Post_04 shows 16.7 percent on only 6 reactions and is watched, not investigated.
- Among the eight high-volume posts (16 or more reactions), the pooled baseline is 4.8 percent; Post_02 is 3.9 times that.
- Every removed reaction has `dwell_ms = 0`, so any dwell average that includes removed rows is understated by about 17 percent.

Each query has a comment header stating the requirement it answers and the question it asks. Screenshots are in [`screenshots/`](screenshots/), in files named `u4_*.png`.

### Unit 5: Connecting the Tables

Unit 5 puts names and context around the producers Unit 4 flagged, and asks a question the earlier reports could not: are there producers that have never had an event? The queries are in [`queries/unit5/`](queries/unit5/), the write-ups and reflection in [`analysis/unit5.md`](analysis/unit5.md), and the recommendation memo for leadership in [`analysis/unit5-finding.md`](analysis/unit5-finding.md). Same `ex603_data` dataset. Catalog: `hashtags`. Junction: `post_hashtags`.

| File | Query | Business question |
|---|---|---|
| [`q5_1.sql`](queries/unit5/q5_1.sql) | 5.1-1 Three-table join | For every reaction, who reacted, to which post, and when? |
| | 5.1-2 Junction traversal | Which hashtags are on the flagged posts, and do they share one? |
| | 5.1-2b Shared tag | Which posts carry the shared tag (tech), and how do their spam counts compare? |
| | 5.1-3 Self join | How do the flagged posts compare with other posts from the same author country? |
| [`q5_2.sql`](queries/unit5/q5_2.sql) | 5.2-A LEFT vs INNER | Which producers does an inner join leave out, and how many? |
| | 5.2-B RIGHT and FULL OUTER | Does a RIGHT JOIN return the same rows, and are there events with no producer? |
| | 5.2-C NOT EXISTS and EXCEPT | Which producers have never had an event, written two ways, and do they agree? |
| | 5.2-C4 Follow-up | What does the posts table say about the producers with no events? |
| [`q5_3.sql`](queries/unit5/q5_3.sql) | 5.3-A CROSS JOIN | How many post-hashtag pairs are possible, and how many are actually used? |
| | 5.3-B EXPLAIN | How does PostgreSQL execute the three-table join, and what would change the plan? |

What the analysis found:

- The three-table join returns all 200 reactions with the user, post and timestamp; the `NOT NULL` foreign keys mean nothing drops out.
- Post_02 and Post_03 share one hashtag (tech), but three other tech posts have no spam at all, and same-country peers with equal or higher volume fail less. Post_03 is the only hidden post among its peers and is still collecting reactions.
- An inner join from `posts` to `likes` excludes 2 of 15 producers: Post_14 and Post_15 have no reactions at all. A LEFT JOIN, a RIGHT JOIN, NOT EXISTS and EXCEPT all identify the same two, and a FULL OUTER JOIN confirms there are no reactions pointing at a missing post.
- Those two posts store a `like_count` of 129 and 84 while the event table has zero likes for either. The data shows the mismatch, not the cause.
- `posts` x `hashtags` gives 15 x 5 = 75 pairs, 25 used and 50 untagged. PostgreSQL runs the three-table join as two hash joins over sequential scans, because both conditions are equalities, the hashed inputs are tiny, and there is no index on `likes.user_id` or `likes.post_id`.

Each query has a comment header stating the requirement it answers and the question it asks. Screenshots are in [`screenshots/`](screenshots/), in files named `u5_*.png`.

### Unit 6: Analytics and the Portfolio

Unit 6 answers the last question: is the failure problem getting better or worse, and what should the team do next quarter? It uses window functions, which keep every row and add a value calculated from nearby rows. The queries are in [`queries/unit6/`](queries/unit6/), the write-ups and reflection in [`analysis/unit6.md`](analysis/unit6.md), and the closing memo for leadership in [`analysis/unit6-finding.md`](analysis/unit6-finding.md). Same `ex603_data` dataset.

| File | Query | Business question |
|---|---|---|
| [`q6_1.sql`](queries/unit6/q6_1.sql) | 6.1-1 Partitioned average | Is a reaction's dwell time unusual for the post it was on? |
| | 6.1-1b GROUP BY version | What does the same average look like collapsed, and what is lost? |
| | 6.1-2 Three rankings | Where does each post stand by number of reactions, and how do `ROW_NUMBER`, `RANK` and `DENSE_RANK` treat ties? |
| | 6.1-3 NTILE bands | Which of four activity bands does each post fall into, and what happens to a tie at a boundary? |
| [`q6_2.sql`](queries/unit6/q6_2.sql) | 6.2-A LAG and LEAD | Is one post's dwell time moving up or down from one reaction to the next? |
| | 6.2-B Running total and moving average | How do spam removals accumulate against a yearly ceiling, and what is the spam rate over the last 30 reactions? |
| | 6.2-C Gap detection | Which posts went 60 days or more without a reaction and then started again? |
| | 6.2-C2 and 6.2-C3 Follow-up | Was the reaction log still recording during those gaps? |
| [`q6_3.sql`](queries/unit6/q6_3.sql) | 6.3-A Top N per category | What are the three reactions with the longest dwell time on each post? |
| | 6.3-B Period over period | How do spam removals change from each month to the next, and is any month missing? |

What the analysis found:

- A window function returns all 200 reactions with their post's average beside them; `GROUP BY` returns the same 13 averages and loses the reactions.
- Posts tie on reaction count four times. The three ranking functions agree until the first tie and end the list at 15, 14 and 11. `NTILE(4)` puts two posts with 18 reactions each in different bands.
- Spam removals stay between 0 and 2 every month: 7 in the first half of 2023 and 5 in the second. The rate over the last 30 reactions never passes 10 percent, drops to zero from mid-October to mid-December, and ends the year at 6.67 percent.
- The running total reached a ceiling of 10 removals on September 4 and finished at 12. One of the two December removals was on Post_02, the post flagged in Unit 4.
- Nine posts have a gap of 60 days or more between reactions. The log kept recording other posts during every gap, and it holds far fewer reactions than the posts' stored like totals, so the gaps reflect how events were recorded and not creators leaving.

## Technical highlights

**NULL-safe filtering ([`q3_2.sql`](queries/unit3/q3_2.sql)).** The original dashboard bug was a "not equal to" filter on `removal_reason`. A comparison with NULL is neither true nor false, so 166 reactions with no removal reason dropped out without an error. Rewriting the filter with `IS NULL` and `COALESCE` made the parts add up to 200 again. This was useful because it explained how a 6 percent rate had been reported as about half.

**Conditional aggregation ([`q4_2.sql`](queries/unit4/q4_2.sql)).** `COUNT(*) FILTER (WHERE ...)` counts failures and totals for every post in a single pass over `likes`. Computing the numerator and the denominator in the same query guarantees they describe the same rows, which is what makes a rate trustworthy.

**Outer joins and anti-joins ([`q5_2.sql`](queries/unit5/q5_2.sql)).** Every earlier report started from the reaction log, so a post with no reactions could not appear. A `LEFT JOIN` from `posts`, confirmed with `NOT EXISTS` and `EXCEPT`, found two posts the inner join had been silently excluding. Writing it three ways and checking that they agree is how I trust the answer.

**Window frames ([`q6_2.sql`](queries/unit6/q6_2.sql)).** `SUM(...) OVER (ORDER BY liked_at ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW)` gives a running total, and changing the frame to `29 PRECEDING` gives a rate over the last 30 reactions. One pattern with two frames shows both where the platform stands and how it got there, without collapsing the 200 rows.

**CTE plus ranking for top N per group ([`q6_3.sql`](queries/unit6/q6_3.sql)).** A window function cannot be filtered in the same query that computes it, because it runs after `WHERE`. Ranking inside a CTE and filtering to `rank <= 3` outside it is the standard pattern, and the choice of `RANK()` over `ROW_NUMBER()` decides whether tied rows are kept or cut.

## Findings and recommendations

**1. The real spam-removal rate is 6 percent, not about half.** Twelve of 200 reactions were removed as spam. The inflated figure came from a filter that discarded every reaction without a removal reason. *Recommendation:* any report that filters on a column containing NULLs should include a check that the pieces add up to the whole.

**2. The failures are concentrated, and the cause looks like accounts, not content.** Post_02 (3 of 16) and Post_03 (2 of 13) have spam rates three to four times the baseline for comparable posts. Their shared hashtag does not explain it, and neither does volume or region. Post_02 was still receiving spam in December. *Recommendation:* review the accounts behind those removals before taking any action against the creators.

**3. The problem is holding steady, and the reaction log needs checking before any trend is trusted.** Monthly spam removals never exceed 2, with 7 in the first half of the year and 5 in the second. That is not worse, and too small to call better. Separately, two posts have no reactions in the log while storing like totals of 129 and 84, and the log is thin for other posts as well. *Recommendation:* reconcile the reaction log against the stored like totals, replace month-over-month percent change on the dashboard with a rolling rate and a count-based alert, and hold next quarter to three spam removals or fewer.

The full reasoning is in the four memos: [Unit 3](analysis/unit3-finding.md), [Unit 4](analysis/unit4-finding.md), [Unit 5](analysis/unit5-finding.md) and [Unit 6](analysis/unit6-finding.md).

## Limitations and future improvements

The main limitation is the size and completeness of the event data. The analysis rests on 200 reactions and 12 failures across one calendar year, so a single removal moves a monthly rate by several points and a month-over-month percent change is close to meaningless. The reaction log also appears to be incomplete: Post_09 has 14 logged reactions against a stored `like_count` of 381. Any trend here describes the reactions that were logged, not necessarily everything that happened.

Three things would address it. A complete reaction log, or a documented sampling rate, would show whether a quiet month is real. A second year of data would allow a year-over-year comparison, which removes seasonality that twelve months cannot show. And a history table for post visibility and removals, with timestamps, would let a gap in a post's activity be matched to the date it was hidden. On the SQL side, the moving average uses a window of 30 rows, which covers between 38 and 72 days depending on activity. With more data I would build a calendar table and use a date-based window so that every point covers the same length of time.

## Video presentation

A short walkthrough of the queries, the findings and one limitation:

**[Watch the video presentation](https://youtu.be/MhKwh-PSDAc)**

## How to run it

These commands assume PostgreSQL is installed and `psql` is on the path. Nothing else is required.

Create the database and load the dataset (tables and data in one script):

```bash
createdb ex603_data
psql -d ex603_data -f schema/social.sql
```

Check that it loaded. This should return 200:

```bash
psql -d ex603_data -c "SELECT COUNT(*) FROM likes;"
```

Run any query file, for example the Unit 6 month-over-month analysis:

```bash
psql -d ex603_data -f queries/unit6/q6_3.sql
```

In pgAdmin, the equivalent is to create a database named `ex603_data`, open the Query Tool, open `schema/social.sql` and run it, then open and run any file under `queries/`.

To build the original design from Units 1 and 2 instead, run [`schema/schema.sql`](schema/schema.sql) against a separate empty database:

```bash
createdb mlb_design
psql -d mlb_design -f schema/schema.sql
```

## Repository guide

- [Schema definition](schema/schema-definition.md) — all five relations, attributes, domains, and primary keys.
- [Integrity constraints](schema/constraints.md) — validation rules, foreign keys, deletion policies, and hashtag cleanup.
- [Modeling justification and reflection](analysis/unit1.md) — the reasoning behind the design and its tradeoffs.
- [Schema DDL](schema/schema.sql) — the PostgreSQL script that creates the full schema.
- [Implementation reasoning](analysis/unit2.md) — creation order, ON DELETE choices, CHECK constraints, and changes from Unit 1.
- [Unit 3 queries](queries/unit3/) — exploration, bug reproduction and repair, and three equivalent query forms.
- [Unit 3 finding](analysis/unit3-finding.md) — memo to the dashboard team on the spam-removal rate.
- [Unit 4 queries](queries/unit4/) — aggregation, grouping, HAVING, conditional aggregation, grouping sets, and a CTE pipeline.
- [Unit 4 write-up](analysis/unit4.md) — Task 4.1 and 4.2 write-ups and the reflection on conditional aggregation.
- [Unit 4 finding](analysis/unit4-finding.md) — breakdown for leadership on the true failure rate and which posts to investigate.
- [Unit 5 queries](queries/unit5/) — multi-table joins, junction traversal, self join, outer joins, anti-joins, CROSS JOIN, and EXPLAIN.
- [Unit 5 write-up](analysis/unit5.md) — Task 5.1 to 5.3 write-ups, the reading of the execution plan, and the reflection on join algorithms.
- [Unit 5 finding](analysis/unit5-finding.md) — memo for leadership on the high-failure posts and the posts that never had an event.
- [Unit 6 queries](queries/unit6/) — partitioned aggregates, ranking functions, NTILE, LAG and LEAD, running totals, moving averages, gap detection, top N per group, and period over period.
- [Unit 6 write-up](analysis/unit6.md) — Task 6.1 to 6.3 write-ups and the reflection on window functions against GROUP BY.
- [Unit 6 finding](analysis/unit6-finding.md) — closing memo for leadership on the direction of the spam problem and the plan for next quarter.
