# BreakdownBuddy — API Contracts (Planned)

No backend server exists in this repository yet. All mobile API calls are typed behind `Source-Code/lib/core/network/api_client.dart` and fail honestly with `API_NOT_CONFIGURED` until `API_BASE_URL` is configured.

## Standard Response Envelope
- Success: `{ "data": { ... }, "statusCode": 200 }`
- Error: `{ "error": { "statusCode": 4xx/5xx, "code": "ERROR_CODE", "message": "..." } }`

## Planned Endpoints
- `GET /health` — readiness check
- `POST /auth/register`, `POST /auth/login`, `POST /auth/logout`
- `GET/PATCH /me/profile`, `GET/POST/PATCH/DELETE /me/vehicles`
- `GET /providers/discover?service=&lat=&lng=&radiusKm=`
- `GET/POST /requests`, `POST /requests/:id/accept`, `POST /requests/:id/status`
- `GET/POST/DELETE /me/emergency-contacts`
- `GET /me/notifications`

All protected endpoints must enforce server-side authentication, role checks, ownership checks, input validation, and authoritative pricing calculation.
