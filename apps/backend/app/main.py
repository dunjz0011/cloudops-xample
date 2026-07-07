import json
import os
from typing import Any

import psycopg
from fastapi import FastAPI

app = FastAPI(title="CloudOps Learning API")


def db_settings() -> dict[str, Any]:
    secret_json = os.getenv("DB_SECRET_JSON", "{}")
    secret = json.loads(secret_json)
    return {
        "host": os.getenv("DB_HOST", "localhost"),
        "dbname": os.getenv("DB_NAME", secret.get("dbname", "appdb")),
        "user": secret.get("username", "appuser"),
        "password": secret.get("password", ""),
        "port": int(os.getenv("DB_PORT", "5432")),
        "connect_timeout": 3,
    }


@app.get("/health")
def health() -> dict[str, str]:
    return {"status": "ok"}


@app.get("/db")
def database_check() -> dict[str, str]:
    with psycopg.connect(**db_settings()) as conn:
        with conn.cursor() as cur:
            cur.execute("select 'ok'")
            value = cur.fetchone()[0]
    return {"database": value}
