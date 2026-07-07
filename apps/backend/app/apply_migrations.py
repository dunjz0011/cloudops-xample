from pathlib import Path

import psycopg

from app.main import db_settings


def main() -> None:
    migrations_dir = Path("migrations")
    migrations = sorted(migrations_dir.glob("V*.sql"))

    with psycopg.connect(**db_settings()) as conn:
        with conn.cursor() as cur:
            cur.execute(
                """
                create table if not exists schema_migrations (
                  version text primary key,
                  applied_at timestamptz not null default now()
                )
                """
            )

            for migration in migrations:
                version = migration.name.split("__", 1)[0]
                cur.execute("select 1 from schema_migrations where version = %s", (version,))
                if cur.fetchone():
                    continue

                cur.execute(migration.read_text())
                cur.execute("insert into schema_migrations (version) values (%s)", (version,))

        conn.commit()


if __name__ == "__main__":
    main()
