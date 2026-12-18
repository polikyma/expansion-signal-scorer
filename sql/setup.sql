-- Builds the database from the CSV files. Safe to run again: it starts over.
-- From the project folder: sqlite3 signals.db < sql/setup.sql

DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS accounts;

CREATE TABLE accounts (
  account_id          TEXT PRIMARY KEY,
  plan                TEXT,     -- free or paid
  created_at          TEXT,     -- YYYY-MM-DD
  devices_now         INTEGER,
  devices_30_days_ago INTEGER,
  uses_business_feature INTEGER  -- 1 if SSO or a subnet router is set up, else 0
);

-- No primary key on user_id: this is the raw table, and the raw file isn't clean.
CREATE TABLE users (
  user_id    TEXT,
  account_id TEXT,              -- matches accounts.account_id
  email      TEXT,
  joined_at  TEXT               -- YYYY-MM-DD
);

.import --csv --skip 1 data/accounts.csv accounts
.import --csv --skip 1 data/users.csv users
