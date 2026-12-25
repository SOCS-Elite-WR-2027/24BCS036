# BreakdownBuddy — Security & Authorization Audit

> **Scope notice:** This is an internal code and authorization control audit. No formal third-party penetration test has been performed.

## Verified Controls (Phase 21)
- **Horizontal isolation:** Verified via `test/security_authorization_test.dart` for vehicles, emergency contacts, assistance requests, and tracking snapshots.
- **Vertical privilege boundaries:** Self-registration as `UserRole.admin` is blocked; non-admins cannot set provider verification status; unverified providers cannot accept requests.
- **Route guards:** `AppRouter` redirects unauthenticated users to `/auth/login` and blocks non-admin access to `/admin/*` and driver access to `/provider/*`.
- **Secrets scan:** Clean (no API keys, private keys, `.env`, or hardcoded passwords committed in tracked files).
- **Location privacy:** Coordinates validated, never logged, hidden until accepted, and cleared on request completion/cancellation.
- **Notification privacy:** Notification previews never expose precise coordinates or phone numbers.

## Residual Risks Before Production
1. No live backend server exists — all current authorization guards must be re-enforced server-side before production use.
2. `LocalAuthRepository` uses a lightweight local digest; production **must** use Argon2/bcrypt/scrypt on the backend and OS secure storage for session tokens.
3. No rate limiting, CORS policy, or TLS certificate pinning exists yet because no server is deployed.
