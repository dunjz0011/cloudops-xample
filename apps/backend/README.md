# Backend

FastAPI sample service for ECS Fargate.

Run locally:

```bash
python -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --reload
```

Endpoints:

- `/health`
- `/db`

Run migrations locally after setting DB environment variables:

```bash
python -m app.apply_migrations
```
