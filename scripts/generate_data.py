"""Generate the synthetic accounts.csv and users.csv used in this project.

All data is fake. Company domains use the reserved .example ending, so none can
belong to a real company. Standard library only, with a fixed seed, so every run
produces the same files.

The data includes realistic problems: personal email addresses, subdomains,
inconsistent case and spacing, duplicate user rows and unusable emails.

Usage: python3 scripts/generate_data.py
"""
import csv
import random
from datetime import date, timedelta
from pathlib import Path

random.seed(42)
TODAY = date(2026, 12, 12)
DATA = Path(__file__).resolve().parent.parent / "data"

# domain: [(plan, users, devices_now, devices_30_days_ago), ...], one tuple per account
COMPANIES = {
    # several free accounts
    "halberdlabs.example": [("free", 5, 14, 8), ("free", 4, 9, 6), ("free", 3, 7, 4), ("free", 3, 6, 4)],
    "northpine.example": [("free", 4, 8, 8), ("free", 3, 6, 5), ("free", 4, 7, 7)],
    "quillworks.example": [("free", 2, 5, 2), ("free", 2, 4, 2), ("free", 1, 3, 2)],
    "tessera.example": [("free", 2, 3, 3), ("free", 1, 2, 2), ("free", 2, 4, 4), ("free", 1, 2, 1)],
    # paid account plus free ones alongside it
    "bramblesoft.example": [("paid", 22, 48, 44), ("free", 3, 6, 4), ("free", 2, 5, 3), ("free", 2, 4, 2)],
    "copperline.example": [("paid", 18, 30, 29), ("free", 2, 3, 3)],
    "dovetailhq.example": [("paid", 14, 41, 24)],
    "everfield.example": [("paid", 25, 52, 55)],
    "fathomic.example": [("paid", 12, 20, 19), ("free", 1, 2, 1)],
    # one or two free accounts
    "gableworks.example": [("free", 13, 27, 15)],
    "hollowaytech.example": [("free", 11, 16, 15)],
    "inkwell.example": [("free", 6, 12, 5), ("free", 5, 8, 5)],
    "juniperdata.example": [("free", 5, 9, 6)],       # exactly 50% growth
    "kestrelops.example": [("free", 10, 14, 14)],     # exactly 10 users
    "lanternio.example": [("free", 4, 5, 9)],
    "mossgate.example": [("free", 3, 4, 4), ("free", 2, 3, 2)],
    "nettlecloud.example": [("free", 1, 2, 1)],       # 100% growth from one device
    "orchardbyte.example": [("free", 2, 3, 0)],       # nothing to divide by
    "pallasgrid.example": [("paid", 8, 15, 14)],
    "ridgeline.example": [("free", 9, 13, 11)],       # gmail user pushes the account to 10
    "saltmarsh.example": [("free", 3, 3, 3)],
}
PERSONAL = ["gmail.com", "gmail.com", "gmail.com", "outlook.com", "yahoo.com", "icloud.com"]
SUBDOMAINS = {  # domain: (prefix, how many users use it)
    "halberdlabs.example": ("eng", 5), "northpine.example": ("dev", 4),
    "bramblesoft.example": ("eu", 4), "gableworks.example": ("eng", 4),
    "inkwell.example": ("ops", 3),
}
# Accounts with SSO or a subnet router set up. domain: positions in its account list
BUSINESS_FEATURE = {
    "halberdlabs.example": [1], "inkwell.example": [0], "ridgeline.example": [0],
    "juniperdata.example": [0], "bramblesoft.example": [0, 2], "copperline.example": [0],
    "dovetailhq.example": [0], "everfield.example": [0],
}
N_PERSONAL_WITH_FEATURE = 2  # hobbyists who run a subnet router at home
N_ACCOUNTS, N_USERS = 60, 300

FIRST = ("ana ben carla dev elena farid grace hugo iris jamal kim leo maya nadia omar priya "
         "quinn rosa sam tara umar vera wes xena yusuf zoe").split()
LAST = ("abbott baker chen diaz evans foster gupta hale ito jones khan lopez meyer novak "
        "ortiz park reyes silva tran walsh").split()
names = [f"{f}.{l}" for f in FIRST for l in LAST]
random.shuffle(names)


def day(start, end):
    return start + timedelta(days=random.randint(0, (end - start).days))


accounts, users = [], []


def add_user(acct, domain):
    users.append({"account": acct, "email": f"{names.pop()}@{domain}",
                  "joined_at": day(acct["created_at"], TODAY)})


def add_account(plan, now, ago):
    # Accounts with devices 30 days ago must be older than 30 days.
    latest = TODAY - timedelta(days=35 if ago else 3)
    earliest = date(2025, 1, 5) if ago else TODAY - timedelta(days=25)
    acct = {"plan": plan, "created_at": day(earliest, latest),
            "devices_now": now, "devices_30_days_ago": ago,
            "uses_business_feature": 0}
    accounts.append(acct)
    return acct


company_accounts = {}
for domain, rows in COMPANIES.items():
    prefix, left = SUBDOMAINS.get(domain, ("", 0))
    for plan, n, now, ago in rows:
        acct = add_account(plan, now, ago)
        company_accounts.setdefault(domain, []).append(acct)
        for _ in range(n):
            use_sub = left > 0 and random.random() < 0.5
            left -= use_sub
            add_user(acct, f"{prefix}.{domain}" if use_sub else domain)

# Personal addresses inside company accounts, plus one contractor whose
# work address puts one account under two company domains.
for domain in ["ridgeline.example", "halberdlabs.example", "bramblesoft.example", "everfield.example"]:
    add_user(company_accounts[domain][0], "gmail.com")
add_user(company_accounts["dovetailhq.example"][0], "copperline.example")

# Everything left is personal accounts. All gmail users would look like one huge company.
n_company = len(accounts)
personal = []
while len(accounts) < N_ACCOUNTS:
    now = random.randint(1, 6)
    personal.append(add_account("free", now, max(1, now - random.randint(0, 2))))
for i in range(N_USERS - len(users)):
    add_user(personal[i % len(personal)], random.choice(PERSONAL))

assert len(accounts) == N_ACCOUNTS and len(users) == N_USERS and personal
assert all(any(u["account"] is a for u in users) for a in accounts)

for domain, positions in BUSINESS_FEATURE.items():
    for i in positions:
        company_accounts[domain][i]["uses_business_feature"] = 1
for acct in personal[:N_PERSONAL_WITH_FEATURE]:
    acct["uses_business_feature"] = 1

# Shuffle before numbering so ids don't follow company order.
random.shuffle(accounts)
random.shuffle(users)
for i, a in enumerate(accounts, 1):
    a["account_id"] = f"ACC-{i:03d}"
for i, u in enumerate(users, 1):
    u["user_id"] = f"USR-{i:04d}"
    u["account_id"] = u["account"]["account_id"]

# Unusable emails never hit the accounts built to sit exactly on a threshold.
protected = ("kestrelops", "ridgeline", "juniperdata", "nettlecloud", "orchardbyte", "copperline")
pool = [u for u in users if not any(p in u["email"] for p in protected)]
broken = random.sample(pool, 8)
for u, bad in zip(broken, ["", "", "", "", "", "   ", "n/a", None]):
    u["email"] = u["email"].split("@")[0] + "@" if bad is None else bad

# Case and whitespace noise.
fine = [u for u in users if u not in broken]
noisy = random.sample(fine, 55)
for i, u in enumerate(noisy):
    local, dom = u["email"].split("@")
    u["email"] = [u["email"].upper(), f"{local}@{dom.capitalize()}",
                  u["email"] + " ", u["email"] + "  ", " " + u["email"].title()][i % 5]

# Duplicates: same user_id again. Some are exact copies, some differ in email case.
dupes = [dict(u) for u in random.sample([u for u in fine if u not in noisy], 7)]
for u in dupes[:3]:
    u["email"] = u["email"].upper()
for u in dupes:
    users.insert(random.randrange(len(users)), u)

DATA.mkdir(exist_ok=True)
for name, rows, cols in [
    ("accounts", accounts, ["account_id", "plan", "created_at", "devices_now", "devices_30_days_ago",
                            "uses_business_feature"]),
    ("users", users, ["user_id", "account_id", "email", "joined_at"]),
]:
    with open(DATA / f"{name}.csv", "w", newline="") as f:
        w = csv.DictWriter(f, cols, extrasaction="ignore", lineterminator="\n")
        w.writeheader()
        w.writerows(rows)
    print(f"{name}.csv: {len(rows)} rows")
