---
title: Flicker API
emoji: 🚀
colorFrom: blue
colorTo: green
sdk: docker
pinned: false
---

# Flicker API
FastAPI backend running on Hugging Face Spaces (Docker).

## Database migrations

Do not run schema changes from FastAPI startup. Before starting or redeploying
the API after model/schema changes, run:

```bash
cd backend
python run_migrations.py
```

The migration runner checks whether each column/table exists before running
DDL. For PostgreSQL it applies `lock_timeout` and `statement_timeout` only
inside the migration transaction, so normal API requests are not affected.
