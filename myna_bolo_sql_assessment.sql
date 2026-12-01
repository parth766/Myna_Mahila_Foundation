/*
===============================================================================
MYNA MAHILA FOUNDATION - DATA ANALYST INTERN TECHNICAL ASSIGNMENT
Task C: SQL Assessment
-------------------------------------------------------------------------------
SQL Dialect : SQLite 3
Source Data : Cleaned tables from myna_bolo_cleaned_data.xlsx
              - users_cleaned (120 unique users)
              - events_cleaned (1,379 rows; U9999 orphan quarantined,
                1 duplicate E00006 removed; E00021 flagged with
                is_valid_for_analysis = 0; E00031 kept with NULL timestamp)
              - chatbot_interactions_cleaned (450 rows; 1 duplicate C00041
                removed; C00013 topic set to 'Unknown'; C00026 message_count
                -1 set to NULL)
===============================================================================
*/

-- ---------------------------------------------------------------------------
-- Pre-join sanity checks (run right after importing the cleaned sheets)
-- ---------------------------------------------------------------------------
-- 1. Verify primary keys are unique:
SELECT 'users_cleaned' AS table_name, COUNT(*) AS total_rows, COUNT(DISTINCT user_id) AS distinct_pks FROM users_cleaned
UNION ALL
SELECT 'events_cleaned', COUNT(*), COUNT(DISTINCT event_id) FROM events_cleaned
UNION ALL
SELECT 'chatbot_interactions_cleaned', COUNT(*), COUNT(DISTINCT interaction_id) FROM chatbot_interactions_cleaned;

-- 2. Verify zero orphan user_ids remain before joining:
SELECT COUNT(*) AS orphan_events
FROM events_cleaned e
LEFT JOIN users_cleaned u ON e.user_id = u.user_id
WHERE u.user_id IS NULL;

SELECT COUNT(*) AS orphan_interactions
FROM chatbot_interactions_cleaned c
LEFT JOIN users_cleaned u ON c.user_id = u.user_id
WHERE u.user_id IS NULL;


-- ===========================================================================
-- QUERY 1: Total number of unique registered users, overall and by state
-- ===========================================================================
-- Note: U0008 had a blank state in the raw file and was standardized to
-- 'Unknown' during cleaning so it stays visible rather than silently dropped.
WITH state_breakdown AS (
    SELECT
        state,
        COUNT(DISTINCT user_id) AS unique_registered_users
    FROM users_cleaned
    GROUP BY state
)
SELECT
    'Overall (All States)' AS state,
    COUNT(DISTINCT user_id) AS unique_registered_users,
    0 AS sort_order
FROM users_cleaned

UNION ALL

SELECT
    state,
    unique_registered_users,
    1 AS sort_order
FROM state_breakdown
ORDER BY sort_order ASC, unique_registered_users DESC, state ASC;


-- ===========================================================================
-- QUERY 2: Total events by event_name and platform
-- ===========================================================================
-- Excludes E00021 ('unknown_event', is_valid_for_analysis = 0) so only
-- recognised product events are counted. Includes E00031 (app_open on Web)
-- because its event_name and platform are valid even though timestamp is NULL.
SELECT
    event_name,
    platform,
    COUNT(*) AS total_events
FROM events_cleaned
WHERE is_valid_for_analysis = 1
GROUP BY event_name, platform
ORDER BY event_name ASC, total_events DESC;


-- ===========================================================================
-- QUERY 3: Users who started a chatbot interaction & % of registered users
-- ===========================================================================
-- Primary definition uses the 'chatbot_start' event in events_cleaned.
-- Cross-check note: 90 users (75.00%) fired 'chatbot_start', whereas 119 users
-- (99.17%) appear in chatbot_interactions_cleaned, pointing to a tracking gap
-- where 29 users entered the chatbot without a 'chatbot_start' event firing.
WITH registered AS (
    SELECT COUNT(DISTINCT user_id) AS total_registered_users
    FROM users_cleaned
),
chatbot_starters AS (
    SELECT COUNT(DISTINCT user_id) AS users_started_chatbot
    FROM events_cleaned
    WHERE event_name = 'chatbot_start'
      AND is_valid_for_analysis = 1
)
SELECT
    cs.users_started_chatbot,
    r.total_registered_users,
    ROUND(100.0 * cs.users_started_chatbot / r.total_registered_users, 2) AS pct_of_registered_users
FROM chatbot_starters cs
CROSS JOIN registered r;


-- ===========================================================================
-- QUERY 4: Monthly Active Users (MAU)
-- ===========================================================================
-- Definition: Unique users recording at least one valid product event in a
-- given calendar month (YYYY-MM). Excludes E00031 (NULL timestamp) and
-- E00021 (unknown_event).
SELECT
    strftime('%Y-%m', event_timestamp) AS calendar_month,
    COUNT(DISTINCT user_id) AS monthly_active_users,
    COUNT(*) AS total_valid_events
FROM events_cleaned
WHERE event_timestamp IS NOT NULL
  AND is_valid_for_analysis = 1
GROUP BY strftime('%Y-%m', event_timestamp)
ORDER BY calendar_month ASC;


-- ===========================================================================
-- QUERY 5: User-level summary (signup date, total events, total chatbot
--          interactions, and most recent activity date)
-- ===========================================================================
-- Pre-aggregating events and chatbot interactions in separate CTEs before
-- joining to users_cleaned avoids a many-to-many row multiplication bug.
-- Most recent activity date checks both tables (using MAX across timestamps).
WITH event_summary AS (
    SELECT
        user_id,
        COUNT(*) AS total_events,
        MAX(event_timestamp) AS last_event_ts
    FROM events_cleaned
    WHERE is_valid_for_analysis = 1
    GROUP BY user_id
),
chatbot_summary AS (
    SELECT
        user_id,
        COUNT(*) AS total_chatbot_interactions,
        MAX(interaction_timestamp) AS last_chat_ts
    FROM chatbot_interactions_cleaned
    GROUP BY user_id
)
SELECT
    u.user_id,
    u.signup_date,
    u.state,
    u.platform,
    COALESCE(e.total_events, 0) AS total_events,
    COALESCE(c.total_chatbot_interactions, 0) AS total_chatbot_interactions,
    CASE
        WHEN e.last_event_ts IS NULL AND c.last_chat_ts IS NULL THEN NULL
        WHEN e.last_event_ts IS NULL THEN date(c.last_chat_ts)
        WHEN c.last_chat_ts IS NULL THEN date(e.last_event_ts)
        ELSE date(MAX(e.last_event_ts, c.last_chat_ts))
    END AS most_recent_activity_date
FROM users_cleaned u
LEFT JOIN event_summary e
    ON u.user_id = e.user_id
LEFT JOIN chatbot_summary c
    ON u.user_id = c.user_id
ORDER BY u.user_id ASC;


-- ===========================================================================
-- QUERY 6: Rank states by number of registered users using a window function
-- ===========================================================================
WITH state_counts AS (
    SELECT
        state,
        COUNT(DISTINCT user_id) AS registered_users
    FROM users_cleaned
    GROUP BY state
)
SELECT
    RANK() OVER (ORDER BY registered_users DESC) AS state_rank,
    state,
    registered_users,
    ROUND(100.0 * registered_users / SUM(registered_users) OVER (), 2) AS pct_share_of_users
FROM state_counts
ORDER BY state_rank ASC, state ASC;


-- ===========================================================================
-- QUERY 7: Users active in their signup month who recorded NO event in the
--          following calendar month
-- ===========================================================================
/*
Retention Definition:
  A user is "retained in Month+1" if they record at least one valid product
  event (is_valid_for_analysis = 1, non-NULL timestamp) in their signup
  calendar month (Month 0) AND at least one valid event in the immediately
  following calendar month (Month 1). This query returns the non-retained
  subset: active in Month 0, absent in Month 1.

Limitations of this definition:
  1. Calendar-month boundary bias: A user signing up on Oct 28 has only 4 days
     left in October to count as Month-0 active, whereas a user signing up on
     Oct 1 has 31 days. Indeed, 39 of 120 users had zero events in Month 0
     and first appeared in Month 1 or Month 2, so they are excluded by the
     "active in signup month" filter.
  2. Event-table scope only: Users who engaged only via chatbot_interactions
     without a tracked platform event in Month 1 would appear churned here.
  3. E00031 (NULL timestamp for U0003) cannot be assigned to a calendar month.
*/
WITH user_cohorts AS (
    SELECT
        user_id,
        signup_date,
        state,
        platform,
        acquisition_channel,
        strftime('%Y-%m', signup_date) AS signup_month,
        strftime('%Y-%m', date(signup_date, 'start of month', '+1 month')) AS following_month
    FROM users_cleaned
),
monthly_user_activity AS (
    SELECT DISTINCT
        user_id,
        strftime('%Y-%m', event_timestamp) AS activity_month
    FROM events_cleaned
    WHERE event_timestamp IS NOT NULL
      AND is_valid_for_analysis = 1
)
SELECT
    uc.user_id,
    uc.signup_date,
    uc.signup_month,
    uc.following_month AS missed_month,
    uc.state,
    uc.platform,
    uc.acquisition_channel
FROM user_cohorts uc
INNER JOIN monthly_user_activity m0
    ON uc.user_id = m0.user_id
   AND uc.signup_month = m0.activity_month
LEFT JOIN monthly_user_activity m1
    ON uc.user_id = m1.user_id
   AND uc.following_month = m1.activity_month
WHERE m1.user_id IS NULL
ORDER BY uc.user_id ASC;
