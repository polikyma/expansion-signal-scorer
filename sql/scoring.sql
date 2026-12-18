-- Scores each company domain for expansion signals and returns the top 10, each with
-- a reason a sales rep can read.
--
-- Rubric (each signal is an assumption, not a known fact):
--   3 or more free accounts at one domain ............ 3 points
--   a free account uses SSO or a subnet router ........ 2 points
--   10 or more users at one domain ..................... 2 points
--   devices across the domain grew 50% or more in 30 days  2 points
--
-- Decisions:
--   Device growth is measured for the whole company, not per account.
--   A company that had 0 devices 30 days ago and has some now counts as growing.
--   An account with users at two domains counts toward both (see check 6).

-- What is each user's email domain? One row per user row in the raw table.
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

-- Which users have a usable company email? Same filters as matching.sql.
-- One row per user row, personal and unusable emails removed.
company_users AS (
    SELECT user_id, account_id, domain
    FROM domains
    WHERE domain NOT IN ('gmail.com', 'icloud.com', 'outlook.com', 'yahoo.com')
        AND INSTR(clean_email, '@') > 0
        AND domain != ''
),

-- Which accounts belong to each company? One row per company and account pair,
-- so each account's devices are counted once per company, not once per user.
company_accounts AS (
    SELECT DISTINCT domain, account_id
    FROM company_users
),

-- What does each company look like? One row per company domain.
company_stats AS (
    SELECT
        ca.domain,
        SUM(CASE WHEN a.plan = 'free' THEN 1 ELSE 0 END) AS free_accounts,
        MAX(CASE WHEN a.plan = 'free' THEN a.uses_business_feature ELSE 0 END)
            AS free_business_feature,
        SUM(a.devices_now) AS devices_now,
        SUM(a.devices_30_days_ago) AS devices_30_days_ago,
        (SELECT COUNT(DISTINCT cu.user_id)
         FROM company_users cu
         WHERE cu.domain = ca.domain) AS users
    FROM company_accounts ca
    JOIN accounts a
        ON ca.account_id = a.account_id
    GROUP BY ca.domain
),

-- Which signals does each company show? One row per company domain, with a
-- 1 or 0 for each signal.
signals AS (
    SELECT
        *,
        CASE WHEN free_accounts >= 3 THEN 1 ELSE 0 END AS many_free_accounts,
        CASE WHEN users >= 10 THEN 1 ELSE 0 END AS many_users,
        CASE
            WHEN devices_30_days_ago = 0 THEN devices_now > 0
            ELSE devices_now * 2 >= devices_30_days_ago * 3   -- up 50% or more
        END AS devices_growing
    FROM company_stats
),

-- How many points does each company get, and why? One row per company domain.
scored AS (
    SELECT
        domain,
        3 * many_free_accounts
          + 2 * free_business_feature
          + 2 * many_users
          + 2 * devices_growing AS score,
        users,
        -- Each piece starts with ', ' or is empty; LTRIM removes the first separator.
        LTRIM(
            CASE WHEN many_free_accounts = 1
                 THEN ', ' || free_accounts || ' free accounts' ELSE '' END
         || CASE WHEN free_business_feature = 1
                 THEN ', SSO or subnet router on a free account' ELSE '' END
         || CASE WHEN many_users = 1
                 THEN ', ' || users || ' users' ELSE '' END
         || CASE
                WHEN devices_growing = 1 AND devices_30_days_ago = 0
                THEN ', devices up from 0 to ' || devices_now || ' in 30 days'
                WHEN devices_growing = 1
                THEN ', devices up '
                     || CAST(ROUND((devices_now - devices_30_days_ago) * 100.0
                                   / devices_30_days_ago) AS INTEGER)
                     || '% in 30 days (' || devices_30_days_ago || ' to ' || devices_now || ')'
                ELSE ''
            END,
        ', ') AS reason
    FROM signals
)

-- The top 10 companies a rep should look at first. RANK gives tied scores the same rank.
SELECT
    RANK() OVER (ORDER BY score DESC) AS rank,
    domain,
    score,
    reason
FROM scored
WHERE score > 0
ORDER BY score DESC, users DESC, domain
LIMIT 10;
