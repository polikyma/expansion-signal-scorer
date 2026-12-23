
-- Check 1. Join fan-out.
-- Found: 307 rows in users before and 307 rows after LEFT JOIN to accounts (all 307 match an
-- account), so there is no join fan-out. For the counts to differ, accounts would have to
-- contain duplicate account_ids.

-- name: user_rows
SELECT COUNT(*) AS user_rows
FROM users;

-- name: joined_rows
SELECT 
    COUNT(*) AS joined_rows,
    COUNT(A.account_id) AS matched_rows
FROM users U
LEFT JOIN accounts A
    ON U.account_id = A.account_id;




-- Check 2. Missing emails.
-- Found: 8 users have unusable emails: 6 blank (one is only spaces), one "n/a"
-- and one with nothing after the @. All 8 are left out of matching.

-- name: unusable_users
WITH cleaned AS (
    SELECT
        user_id, 
        account_id, 
        LOWER(TRIM(email)) AS clean_email
    FROM users
),
domains AS (
    SELECT 
        user_id, 
        account_id, 
        clean_email,
        SUBSTR(clean_email, INSTR(clean_email, '@') + 1) AS domain
    FROM cleaned
)
SELECT 
    COUNT(DISTINCT user_id) AS unusable_users
FROM domains
WHERE 
    domain = '' 
    OR 
    clean_email IS NULL
    OR
    INSTR(clean_email, '@') = 0;




-- Check 3. Duplicates.
-- Found: 7 user_ids appear twice. 3 of them have different capitalization in their
-- emails, so SELECT DISTINCT * would miss them. Matching counts DISTINCT user_id instead.

-- name: duplicate_users
SELECT 
    user_id,
    COUNT(*) AS times_listed,
    COUNT(DISTINCT email) AS email_versions
FROM users
GROUP BY user_id
HAVING COUNT(*) > 1;




-- Check 4. Personal users.
-- Found: 76 users were excluded for using gmail.com, icloud.com, outlook.com or yahoo.com.
-- Limitation: This list only covers the providers seen in this data. A provider that 
-- isn't listed (hotmail.com, aol.com) would be counted as a company. 

-- name: personal_users
WITH cleaned AS (
    SELECT
        user_id, 
        account_id, 
        LOWER(TRIM(email)) AS clean_email
    FROM users
),
domains AS (
    SELECT 
        user_id, 
        account_id, 
        clean_email,
        SUBSTR(clean_email, INSTR(clean_email, '@') + 1) AS domain
    FROM cleaned
)
SELECT 
    COUNT(DISTINCT user_id) AS personal_users
FROM domains
WHERE 
    domain IN ('gmail.com', 'icloud.com', 'outlook.com', 'yahoo.com');




-- Check 5. Totals.
-- Found: Counting distinct people (user_id) rather than rows,
--        216 company users + 76 personal users + 8 unusable users = 300 distinct users,
--        which matches SELECT COUNT(DISTINCT user_id) FROM users (300).

-- name: user_groups
WITH cleaned AS (
    SELECT
        user_id, 
        account_id, 
        LOWER(TRIM(email)) AS clean_email
    FROM users
),
domains AS (
    SELECT 
        user_id, 
        account_id, 
        clean_email,
        SUBSTR(clean_email, INSTR(clean_email, '@') + 1) AS domain
    FROM cleaned
)
SELECT
    CASE
        WHEN clean_email IS NULL OR INSTR(clean_email, '@') = 0 OR domain = '' THEN 'unusable'
        WHEN domain IN ('gmail.com', 'icloud.com', 'outlook.com', 'yahoo.com') THEN 'personal'
        ELSE 'company'
    END AS user_group,
    COUNT(DISTINCT user_id) AS users
FROM domains
GROUP BY user_group;

-- name: total_users
SELECT COUNT(DISTINCT user_id) AS total_users FROM users;




-- Check 6. Accounts counted under more than one company.
-- Found: 9 accounts have users at two company domains. 8 are a company and its own
-- subdomain (gableworks.example and eng.gableworks.example). Only ACC-050 is shared by
-- two different companies (dovetailhq.example and copperline.example). Scoring allows
-- this, so these accounts' devices count toward both domains. Known limitation.

-- name: shared_accounts
WITH cleaned AS (
    SELECT 
        user_id,
        account_id, 
        LOWER(TRIM(email)) AS clean_email
    FROM users
),
domains AS (
    SELECT
        user_id,
        account_id,
        clean_email, 
        SUBSTR(clean_email, INSTR(clean_email, '@') + 1) AS domain
    FROM cleaned
),
company_accounts AS (
    SELECT DISTINCT domain, account_id
    FROM domains
    WHERE domain NOT IN ('gmail.com', 'icloud.com', 'outlook.com', 'yahoo.com')
        AND INSTR(clean_email, '@') > 0
        AND domain != ''
)
SELECT
    account_id,
    COUNT(*) AS domains,
    GROUP_CONCAT(domain, ', ') AS domain_list
FROM company_accounts
GROUP BY account_id
HAVING COUNT(*) > 1;



