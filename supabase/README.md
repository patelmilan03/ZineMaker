# Supabase (M8 backend)

Database schema and (from step 3) Edge Functions for accounts and Pro
templates. Design: `docs/pro-accounts-payments.md`. Payments are deferred
(`docs/payments.md`), so there are no payment tables here.

| Path | What |
|---|---|
| `config.toml` | Supabase CLI settings for local runs and CI (no secrets) |
| `migrations/` | SQL migrations, applied in file-name order |
| `tests/database/` | pgTAP tests, run with `supabase test db` |

## Where the tests run

- **Now:** GitHub Actions, job `supabase` in `.github/workflows/ci.yml` (the runners have Docker).
- **Later, on your PC:** the same commands with Docker Desktop. Nothing is installed yet.

## Local runs (later)

1. Start Docker Desktop.
2. From the repo root, run the CLI through npx (pinned to the CI version):

```powershell
npx supabase@2.122.1 db start
```

```powershell
npx supabase@2.122.1 test db
```

```powershell
npx supabase@2.122.1 db reset
```

```powershell
npx supabase@2.122.1 stop
```

`db start` starts Postgres in Docker and applies `migrations/`; `test db` runs
`tests/database/`; `db reset` re-applies migrations from scratch; `stop` shuts
the containers down.

## Schema summary

- `pro_grants`: who has Pro and until when. For now only `friend_key` and
  `manual` grants, written by the service role.
- `templates`: owner-only rows (RLS). Reading is always allowed; writing needs
  Pro. 64 KB body, 200 live templates per account, light body check (the full
  rules are `shared/schema/template.v1.json`). Deleted 45 days after Pro ends
  (pg_cron, daily).
- `rate_buckets` + `take_rate_token()`: fixed-window rate limits for the Edge
  Functions, service role only.
- `keepalive()`: one real query for the GitHub Actions keepalive.
- Deleting a user in Supabase Auth cascades to all of their rows.
