# Signal scorer

A SQL project that finds companies quietly adopting a free product and explains, in plain
words, why each one is worth a sales rep's time. It runs on synthetic data.

## The problem

In a product with a free plan, companies often adopt from the bottom up: several people
sign up on their own, each with a separate free account. Nobody tells sales, so the signal
sits in the data. A rep doesn't need a long list. They need a short one, where each
company comes with a reason they can act on.

## How it works

1. **Matching** (`sql/matching.sql`): cleans emails, splits out the domain, and groups
   users into companies by domain. Personal domains such as gmail.com are left out,
   because they don't say where someone works.
2. **Scoring** (`sql/scoring.sql`): gives each company points for the signals below. They
   are guesses, based on public information, about what bottom-up adoption looks like. A
   real version would test them against which companies actually went on to buy.

   | Signal | Points |
   | --- | --- |
   | 3 or more free accounts at one company domain | 3 |
   | A free account uses SSO or a subnet router (a business setup, not a homelab) | 2 |
   | 10 or more users at one company domain | 2 |
   | Devices across the company grew 50% or more in 30 days | 2 |

   It returns the top 10 companies with a score and a reason, such as
   *"4 free accounts, SSO or subnet router on a free account, 10 users, devices up 64% in
   30 days (22 to 36)"*.
3. **Checks** (`sql/checks.sql`): six checks on the data behind the scores: join fan-out,
   unusable emails, duplicate users, personal domains, totals that add up, and accounts
   counted under more than one company. Each check has a comment saying what it found.

I also checked 3 of the top 10 companies by hand against the raw rows. All three scores
matched.

## Findings

- **One clear lead.** halberdlabs.example shows every signal: 4 separate free accounts,
  one with SSO or a subnet router, 10 users, and devices up 64% in 30 days.
- **Subdomains split companies.** Four of the top 10 are two pairs: halberdlabs.example
  with eng.halberdlabs.example, and northpine.example with dev.northpine.example. Each
  pair is one company shown twice, with its signals split between the two.
- **The surprise: a paying customer ranks 4th.** dovetailhq.example has a single account,
  ACC-050, and it's already paid. It scores on 13 users and devices up 71%. That's an
  upsell, not a conversion, and the rubric doesn't tell the two apart. ACC-050 is also the
  one account shared by two different companies, so I checked whether the growth is really
  dovetailhq's. 13 of its 15 users have a dovetailhq.example email (one is from
  copperline.example, one has a blank email), so the growth almost certainly is. Devices
  are recorded per account, not per user, so that can't be proven from this data.

## Known limitations

- **Subdomains are separate companies.** eng.acme.com and acme.com are scored apart. A fix
  would map each domain to its parent domain before grouping, using a public suffix list
  to handle cases like .co.uk.
- **Shared accounts count twice.** An account with users at two domains counts toward both
  companies. In this data, 8 of the 9 such accounts are a company plus its own subdomain,
  so fixing subdomains fixes most of this. The one real case, ACC-050, changes no score:
  one copperline.example user brings the account's 41 devices into copperline's total,
  but copperline still doesn't reach 50% growth. A fix would give each account to the
  domain most of its users have.
- **Growth is per company.** A fast-growing team inside a large company with flat usage is
  missed. Small numbers also look dramatic: 1 device to 2 counts as 100% growth.
- **The personal domain list is hard-coded** to the four providers in this data. A real
  version would use a maintained list of free email providers.

## What I'd ask a sales rep before trusting it

- Of the companies you've closed from free accounts, what did they look like beforehand?
  Do these signals match, and which ones mattered most?
- Is a paying customer adding users and devices worth the same call as a company that
  hasn't paid yet, or should it go to account management instead?
- How many leads a week can you actually work? That sets how short the list should be.

## How I used Claude Code and what I checked

I built this to practice SQL, with Claude Code as a reviewer. Claude Code wrote the data
generator, the database setup and the scoring CTEs after the first one. I wrote the
matching query and the checks, and Claude Code reviewed each one by running it.

I also wrote `runner.py`, one step at a time: Claude Code explained each concept with an
example on different data, then reviewed my code by running it.

What the review caught:

- A join on the wrong columns still returned the expected 307 rows, so the check looked
  like it passed. Adding a count of matched rows showed that nothing had matched.
- My first duplicate check ran on filtered data and kept the matching filter, which hid 4
  of the 7 duplicate users.
- I passed '@' to `SUBSTR` where it needed `INSTR(clean_email, '@')`. SQLite turned the
  text into 0, so the query ran without errors and returned whole emails.
- A grouped query selected a column that was neither grouped nor aggregated. SQLite ran it
  and silently showed one of two values. Postgres would have refused.
- In `runner.py`, I wrote `conn.commit` without the parentheses. Python gives no error for
  that and the row count would have looked right, but the rows would not have been saved.

What I checked myself:

- Each validation check against the full raw table, not the filtered data, with a comment
  saying what it found. The user counts add up: 216 company + 76 personal + 8 unusable =
  300 distinct users.
- The scoring, by recounting 3 of the top 10 companies (halberdlabs, dovetailhq, tessera)
  from the raw rows. All three scores matched.
- Whether dovetailhq's growth belongs to it, since its account is shared (see Findings).
- That the hard-coded personal domain list was too narrow (see Known limitations).
- My top 3 first came out as `[1, 2, 3]`. I printed the list to debug, and asked Claude for
  help - turns out I was reading the wrong column.

## How to run it

Requires `sqlite3`. From the project folder:

```sh
sqlite3 signals.db < sql/setup.sql                                          # build the database
sqlite3 -readonly -box -nullvalue NULL signals.db < sql/scoring.sql         # top 10
sqlite3 -readonly -box -nullvalue NULL signals.db < sql/checks.sql          # checks
```

Or run everything at once with Python 3.9 or newer, from the project folder:

```sh
python3 runner.py
```

It rebuilds the database, prints the result of each check, and prints the
top 3 companies. It doesn't stop on a bad result yet. That's the next step.

The data in `data/` is synthetic, made by `scripts/generate_data.py`. The company names
are invented.
