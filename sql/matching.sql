-- This query groups users into companies by email domain, largest first. 
--
-- Personal domains (gmail.com etc) are excluded because they don't show which company
-- someone works for. A shared company domain connects separate signups that may
-- belong to the same team.
--
-- Users are counted with DISTINCT because some appear more than once in the raw data.
--
-- Known limitations: subdomains (eng.acme.com) count as separate companies.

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
    domain,
    COUNT(DISTINCT user_id) AS users,
    COUNT(DISTINCT account_id) AS accounts
FROM domains
WHERE domain NOT IN ('gmail.com', 'icloud.com', 'outlook.com', 'yahoo.com')
    AND INSTR(clean_email, '@') > 0
    AND domain != ''
GROUP BY domain
ORDER BY users DESC, accounts DESC;