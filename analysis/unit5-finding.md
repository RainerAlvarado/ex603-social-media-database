# Unit 5 Finding: Two different problems behind the underperforming posts

**To:** Leadership team
**From:** Trust and Data
**Re:** Who is behind the high-failure posts, and two posts the earlier reports never showed you

## Where this picks up

The last report named two posts with unusually high spam-removal rates: Post_02, with 3 of 16 reactions removed as spam, and Post_03, with 2 of 13. You asked who these producers are and what might explain their numbers. While connecting the reaction records to the rest of the platform, we also found two posts that every earlier report left out entirely, because they have never received a single reaction. On a dashboard the two groups look alike, since both read as underperforming. They are different problems and they need different responses.

## The posts that fail often

For Post_02 and Post_03, we checked the usual explanations and most of them do not hold up. The two posts share one topic tag, "tech," but three other tech posts have no spam at all, so the topic is not the cause. Activity level is not the cause either: posts from the same region with the same or more reactions have far fewer removals. What does stand out is that the five spam removals across the two posts come from five accounts, two of which also have spam removals on other posts, and that Post_03 is currently hidden from the platform yet is still collecting reactions, nearly a third of them spam or under review.

Our recommendation is a targeted review of the specific accounts behind the spam removals on these two posts, rather than of the posts themselves. If the same few accounts keep appearing, the fix is on the account side and the creators may not be at fault. Separately, someone should confirm whether a hidden post is supposed to keep receiving reactions at all. If it is not, that is a product defect inflating Post_03's numbers, and it should be fixed before any judgment is made about the creator.

## The posts that never started

Post_14 and Post_15 are live and have been since 2022, but our reaction records contain nothing for either one. There is a complication. The post records themselves say Post_14 has 129 likes and Post_15 has 84. The reaction log says zero. Those two numbers cannot both be right. Neither post carries any topic tag, which also makes them harder for users to find.

The data proves there is a gap between the stored like totals and the recorded reactions. It does not say why. The reactions may have happened and never been saved, they may have been deleted, or the stored totals may simply be wrong. Until someone checks the system that records reactions, we should not say these creators had no engagement, and we should not say they had 129 and 84 likes either.

Our recommendation here is a data investigation, not a performance conversation. The data engineering team should reconcile the stored like totals against the reaction log for every post, not just these two. If reactions are being lost, that needs fixing before reaction data is used for any creator payout, because these creators would be underpaid. If the totals are wrong, the numbers creators see on their own posts are wrong too. In the meantime, adding topic tags to both posts is a cheap step that can only help.

## One change to how reports are built

Every earlier per-post report started from the reaction log, so a post with no reactions could never appear in it. The report looked complete while silently missing two posts. Going forward, any report meant to cover all producers should start from the list of posts and attach the reaction data to it, so a post with zero activity shows up as a zero instead of disappearing. The same check we asked for in the Unit 3 finding applies: if the pieces do not add up to the whole, something has been dropped.

## Summary

Post_02 and Post_03 need a trust review focused on a few accounts. Post_14 and Post_15 need a data investigation. Treating both groups the same way, for example by lowering payouts for all four, would penalize two creators for a gap in our own data.
