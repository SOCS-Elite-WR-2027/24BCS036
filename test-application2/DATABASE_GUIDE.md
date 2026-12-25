# BreakdownBuddy — Database & Migration Guide

- **Current state:** No database server or ORM is provisioned in this repository; runtime uses local in-memory repositories for offline-first tests.
- **Reference schema:** [001_initial_schema.sql](database/migrations/001_initial_schema.sql) uses `CREATE TABLE IF NOT EXISTS`, foreign keys, `CHECK` constraints, `UNIQUE` constraints, and targeted indexes.

## Safe Migration Rules
1. Always take a verified backup before running migrations against any shared database.
2. Prefer additive, data-preserving migrations — never run destructive drops or resets on user data.
3. Test every migration against a disposable database before production rollout.
4. Use server-side transactions for atomic provider assignment (`UPDATE assistance_requests SET status='accepted', assigned_provider_id=? WHERE id=? AND status='pending'`).
