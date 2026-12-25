# Phase 22 — Payment Workflow (Conditional)

- **Status:** `BLOCKED` *(no payment provider account, test credentials, or backend webhook endpoint configured)*
- **Date:** `2026-12-25`
- **Commit Message:** `feat(phase-22): implement secure payment workflow`
- **Previous Phase Commit:** Phase 21 `93e5bc7` (verified pushed to `origin/main`)

## Summary
- Did **not** invent a fake payment gateway or simulate payment success.
- Added an honest non-payment `PaymentsScreen` clearly disclosing that online payments are disabled and confirming no card numbers or CVVs are stored.
- To enable real payments later: configure `PAYMENT_PROVIDER` and signed backend webhooks in a server deployment.
