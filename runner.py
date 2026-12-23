import sqlite3
import csv

def main():
    db_path = "signals.db"

    setup_sql = ""
    with open("sql/setup.sql") as file:
        for line in file:
            if not line.startswith(".import"):
                setup_sql += line

    conn = sqlite3.connect(db_path)
    conn.executescript(setup_sql)

    with open("data/accounts.csv", newline="") as file:
        reader = csv.reader(file)
        next(reader)
        conn.executemany("INSERT INTO accounts VALUES (?, ?, ?, ?, ?, ?)", reader)

    with open("data/users.csv", newline="") as file:
        reader = csv.reader(file)
        next(reader)
        conn.executemany("INSERT INTO users VALUES (?, ?, ?, ?)", reader)

    conn.commit()

    queries = {}
    name = None

    with open("sql/checks.sql") as file:
        for line in file:
            if line.startswith("-- name:"):
                name = line.removeprefix("-- name:").strip()
                queries[name] = ""
            elif name:
                queries[name] += line

    user_rows = conn.execute(queries["user_rows"]).fetchone()[0]
    joined_rows, matched = conn.execute(queries["joined_rows"]).fetchone()
    print(f"Check 1: {user_rows} users, {joined_rows} joined, {matched} matched")

    unusable_users = conn.execute(queries["unusable_users"]).fetchone()[0]
    print(f"Check 2: {unusable_users}")

    duplicate_users = conn.execute(queries["duplicate_users"]).fetchall()
    print(f"Check 3: {len(duplicate_users)}")

    personal_users = conn.execute(queries["personal_users"]).fetchone()[0]
    print(f"Check 4: {personal_users}")

    ug_rows = conn.execute(queries["user_groups"]).fetchall()
    groups = dict(ug_rows)
    total = conn.execute(queries["total_users"]).fetchone()[0]
    company = groups.get("company", 0)
    personal = groups.get("personal", 0)
    unusable = groups.get("unusable", 0)
    print(f"Check 5: {company} + {personal} + {unusable} = {total}")

    shared_account_rows = conn.execute(queries["shared_accounts"]).fetchall()
    print(f"Check 6: {len(shared_account_rows)}")

    with open("sql/scoring.sql") as file:
        scoring_sql = file.read()

    scoring_rows = conn.execute(scoring_sql).fetchall()

    domains = []
    for row in scoring_rows[:3]:
        domains.append(row[1])

    print(f"Top 3: {', '.join(domains)}")

    conn.close()

if __name__ == "__main__":
    main()