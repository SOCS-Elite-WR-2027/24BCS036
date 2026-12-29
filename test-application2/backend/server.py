"""BreakdownBuddy REST API server with SQLite persistence and strict RBAC."""

from __future__ import annotations

import argparse
import json
import os
import re
import uuid
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse

from db import (
    DEFAULT_DB_PATH,
    DEFAULT_SECRET_PATH,
    VALID_VERIFICATION_STATUSES,
    authenticate_token,
    create_session,
    get_connection,
    hash_password,
    init_db,
    load_or_create_secret,
    provider_row_to_dict,
    utc_now,
    verify_password,
)
from provision_admin import validate_admin_password

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


class BackendApp:
    """Testable request router & database handler."""

    def __init__(
        self,
        *,
        db_path: str | Path = DEFAULT_DB_PATH,
        secret_path: str | Path = DEFAULT_SECRET_PATH,
    ) -> None:
        self.db_path = Path(db_path)
        init_db(self.db_path)
        self.secret = load_or_create_secret(secret_path)

    def handle_request(
        self,
        *,
        method: str,
        path: str,
        headers: dict[str, str] | None = None,
        body: bytes = b"",
    ) -> tuple[int, dict[str, Any]]:
        parsed = urlparse(path)
        route = parsed.path.rstrip("/") or "/"
        hdrs = {k.lower(): v for k, v in (headers or {}).items()}

        if method == "GET" and route == "/health":
            conn = get_connection(self.db_path)
            try:
                admin_count = conn.execute(
                    "SELECT COUNT(*) FROM users WHERE role = 'admin'"
                ).fetchone()[0]
            finally:
                conn.close()
            return HTTPStatus.OK, {
                "status": "ok",
                "database": "sqlite",
                "adminProvisioned": admin_count > 0,
            }

        if method == "POST" and route == "/api/auth/register":
            return self._register(body)

        if method == "POST" and route == "/api/auth/login":
            return self._login(body)

        if method == "GET" and route == "/api/auth/me":
            return self._me(hdrs)

        if method == "POST" and route == "/api/auth/logout":
            return self._logout(hdrs)

        if method == "POST" and route == "/api/admin/bootstrap":
            return self._admin_bootstrap(body)

        if method == "GET" and route == "/api/providers":
            return self._list_providers(hdrs)

        if method == "POST" and route == "/api/providers":
            return self._create_provider(hdrs, body)

        if method == "PATCH" and route.startswith("/api/providers/"):
            provider_id = route.removeprefix("/api/providers/").strip("/")
            if "/" not in provider_id and provider_id:
                return self._update_own_provider(hdrs, provider_id, body)

        if method == "GET" and route == "/api/admin/providers":
            return self._admin_list_providers(hdrs)

        if method == "GET" and route == "/api/admin/overview":
            return self._admin_overview(hdrs)

        if (
            method == "PATCH"
            and route.startswith("/api/admin/providers/")
            and route.endswith("/verification")
        ):
            provider_id = (
                route.removeprefix("/api/admin/providers/")
                .removesuffix("/verification")
                .strip("/")
            )
            if provider_id:
                return self._admin_verify_provider(hdrs, provider_id, body)

        return HTTPStatus.NOT_FOUND, {
            "code": "NOT_FOUND",
            "message": f"Route {method} {route} not found.",
        }

    def _parse_json(self, body: bytes) -> dict[str, Any] | None:
        if not body:
            return {}
        try:
            data = json.loads(body.decode("utf-8"))
            return data if isinstance(data, dict) else None
        except (UnicodeDecodeError, json.JSONDecodeError):
            return None

    def _require_auth(
        self, headers: dict[str, str]
    ) -> tuple[dict[str, Any] | None, tuple[int, dict[str, Any]] | None]:
        auth_header = headers.get("authorization", "")
        if not auth_header.lower().startswith("bearer "):
            return None, (
                HTTPStatus.UNAUTHORIZED,
                {"code": "UNAUTHORIZED", "message": "Authentication required."},
            )
        token = auth_header[7:].strip()
        conn = get_connection(self.db_path)
        try:
            session = authenticate_token(conn, token=token, secret=self.secret)
        finally:
            conn.close()
        if session is None:
            return None, (
                HTTPStatus.UNAUTHORIZED,
                {"code": "SESSION_EXPIRED", "message": "Invalid or expired session."},
            )
        return session, None

    def _require_admin(
        self, headers: dict[str, str]
    ) -> tuple[dict[str, Any] | None, tuple[int, dict[str, Any]] | None]:
        session, err = self._require_auth(headers)
        if err is not None:
            return None, err
        if session["role"] != "admin":
            return None, (
                HTTPStatus.FORBIDDEN,
                {
                    "code": "FORBIDDEN",
                    "message": "Administrator role required.",
                },
            )
        return session, None

    def _admin_bootstrap(self, body: bytes) -> tuple[int, dict[str, Any]]:
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }

        full_name = str(payload.get("fullName", "")).strip()
        email = str(payload.get("email", "")).strip().lower()
        password = str(payload.get("password", ""))

        if len(full_name) < 2:
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "Enter administrator full name.",
            }
        if not EMAIL_RE.match(email):
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "Enter a valid email address.",
            }
        try:
            validate_admin_password(password)
            password_hash = hash_password(password)
        except ValueError as exc:
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": str(exc),
            }

        conn = get_connection(self.db_path)
        try:
            admin_count = conn.execute(
                "SELECT COUNT(*) FROM users WHERE role = 'admin'"
            ).fetchone()[0]
            if admin_count > 0:
                return HTTPStatus.FORBIDDEN, {
                    "code": "ADMIN_ALREADY_PROVISIONED",
                    "message": "An administrator account already exists. Initial setup is disabled.",
                }

            existing = conn.execute(
                "SELECT id FROM users WHERE email = ?",
                (email,),
            ).fetchone()
            if existing is not None:
                return HTTPStatus.CONFLICT, {
                    "code": "DUPLICATE_ACCOUNT",
                    "message": "An account with this email already exists.",
                }

            user_id = f"adm_{uuid.uuid4().hex[:12]}"
            conn.execute(
                """
                INSERT INTO users (id, full_name, email, password_hash, role, created_at)
                VALUES (?, ?, ?, ?, 'admin', ?)
                """,
                (user_id, full_name, email, password_hash, utc_now().isoformat()),
            )
            conn.commit()
            token, expires_at = create_session(conn, user_id=user_id, secret=self.secret)
            return HTTPStatus.CREATED, {
                "user": {
                    "userId": user_id,
                    "email": email,
                    "fullName": full_name,
                    "role": "admin",
                },
                "token": token,
                "expiresAt": expires_at,
            }
        finally:
            conn.close()

    def _register(self, body: bytes) -> tuple[int, dict[str, Any]]:
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }

        full_name = str(payload.get("fullName", "")).strip()
        email = str(payload.get("email", "")).strip().lower()
        password = str(payload.get("password", ""))
        role = str(payload.get("role", "driver")).strip()

        if role == "admin":
            return HTTPStatus.FORBIDDEN, {
                "code": "ADMIN_SELF_REGISTER_BLOCKED",
                "message": "Administrator accounts cannot be self-registered.",
            }
        if role not in ("driver", "provider"):
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_ROLE",
                "message": "Role must be driver or provider.",
            }
        if len(full_name) < 2:
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "Enter your full name.",
            }
        if not EMAIL_RE.match(email):
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "Enter a valid email address.",
            }
        try:
            password_hash = hash_password(password)
        except ValueError as exc:
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": str(exc),
            }

        conn = get_connection(self.db_path)
        try:
            existing = conn.execute(
                "SELECT id FROM users WHERE email = ?",
                (email,),
            ).fetchone()
            if existing is not None:
                return HTTPStatus.CONFLICT, {
                    "code": "DUPLICATE_ACCOUNT",
                    "message": "An account with this email already exists.",
                }

            user_id = f"usr_{uuid.uuid4().hex[:12]}"
            conn.execute(
                """
                INSERT INTO users (id, full_name, email, password_hash, role, created_at)
                VALUES (?, ?, ?, ?, ?, ?)
                """,
                (user_id, full_name, email, password_hash, role, utc_now().isoformat()),
            )
            conn.commit()
            token, expires_at = create_session(conn, user_id=user_id, secret=self.secret)
            return HTTPStatus.CREATED, {
                "user": {
                    "userId": user_id,
                    "email": email,
                    "fullName": full_name,
                    "role": role,
                },
                "token": token,
                "expiresAt": expires_at,
            }
        finally:
            conn.close()

    def _login(self, body: bytes) -> tuple[int, dict[str, Any]]:
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }

        email = str(payload.get("email", "")).strip().lower()
        password = str(payload.get("password", ""))
        if not email or not password:
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "Email and password are required.",
            }

        conn = get_connection(self.db_path)
        try:
            user = conn.execute(
                "SELECT id, full_name, email, password_hash, role FROM users WHERE email = ?",
                (email,),
            ).fetchone()
            if user is None or not verify_password(password, user["password_hash"]):
                return HTTPStatus.UNAUTHORIZED, {
                    "code": "INVALID_CREDENTIALS",
                    "message": "Invalid email or password.",
                }
            token, expires_at = create_session(conn, user_id=user["id"], secret=self.secret)
            return HTTPStatus.OK, {
                "user": {
                    "userId": user["id"],
                    "email": user["email"],
                    "fullName": user["full_name"],
                    "role": user["role"],
                },
                "token": token,
                "expiresAt": expires_at,
            }
        finally:
            conn.close()

    def _me(self, headers: dict[str, str]) -> tuple[int, dict[str, Any]]:
        session, err = self._require_auth(headers)
        if err is not None:
            return err
        return HTTPStatus.OK, {
            "user": {
                "userId": session["userId"],
                "email": session["email"],
                "fullName": session["fullName"],
                "role": session["role"],
            },
            "expiresAt": session["expiresAt"],
        }

    def _logout(self, headers: dict[str, str]) -> tuple[int, dict[str, Any]]:
        session, err = self._require_auth(headers)
        if err is not None:
            return err
        conn = get_connection(self.db_path)
        try:
            conn.execute(
                "UPDATE sessions SET revoked = 1 WHERE token_id = ?",
                (session["tokenId"],),
            )
            conn.commit()
        finally:
            conn.close()
        return HTTPStatus.OK, {"status": "logged_out"}

    def _list_providers(self, headers: dict[str, str]) -> tuple[int, dict[str, Any]]:
        session, err = self._require_auth(headers)
        if err is not None:
            return err

        conn = get_connection(self.db_path)
        try:
            if session["role"] == "admin":
                rows = conn.execute(
                    """
                    SELECT p.*, u.email AS owner_email, u.full_name AS owner_name
                    FROM providers p
                    JOIN users u ON u.id = p.owner_user_id
                    ORDER BY p.created_at DESC
                    """
                ).fetchall()
            elif session["role"] == "provider":
                rows = conn.execute(
                    """
                    SELECT p.*, u.email AS owner_email, u.full_name AS owner_name
                    FROM providers p
                    JOIN users u ON u.id = p.owner_user_id
                    WHERE p.owner_user_id = ? OR (p.verification_status = 'verified' AND p.is_available = 1)
                    ORDER BY p.created_at DESC
                    """,
                    (session["userId"],),
                ).fetchall()
            else:
                rows = conn.execute(
                    """
                    SELECT p.*
                    FROM providers p
                    WHERE p.verification_status = 'verified' AND p.is_available = 1
                    ORDER BY p.created_at DESC
                    """
                ).fetchall()
            return HTTPStatus.OK, {
                "providers": [provider_row_to_dict(r) for r in rows],
            }
        finally:
            conn.close()

    def _create_provider(
        self, headers: dict[str, str], body: bytes
    ) -> tuple[int, dict[str, Any]]:
        session, err = self._require_auth(headers)
        if err is not None:
            return err
        if session["role"] not in ("provider", "admin"):
            return HTTPStatus.FORBIDDEN, {
                "code": "FORBIDDEN",
                "message": "Only service providers can register a provider profile.",
            }
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }

        business_name = str(payload.get("businessName", "")).strip()
        contact_phone = str(payload.get("contactPhone", "")).strip()
        services = payload.get("services", [])
        service_area_label = str(payload.get("serviceAreaLabel", "")).strip()
        coverage_radius_km = float(payload.get("coverageRadiusKm", 10))
        lat = payload.get("lat")
        lng = payload.get("lng")

        if (
            not business_name
            or not contact_phone
            or not service_area_label
            or not isinstance(services, list)
            or not services
            or coverage_radius_km <= 0
        ):
            return HTTPStatus.BAD_REQUEST, {
                "code": "VALIDATION_ERROR",
                "message": "All provider profile fields are required.",
            }

        conn = get_connection(self.db_path)
        try:
            existing = conn.execute(
                "SELECT id FROM providers WHERE owner_user_id = ?",
                (session["userId"],),
            ).fetchone()
            if existing is not None:
                return HTTPStatus.CONFLICT, {
                    "code": "PROVIDER_EXISTS",
                    "message": "A provider profile already exists for this account.",
                }

            provider_id = f"prv_{uuid.uuid4().hex[:12]}"
            conn.execute(
                """
                INSERT INTO providers (
                  id, owner_user_id, business_name, contact_phone,
                  supported_services, service_area_label, coverage_radius_km,
                  latitude, longitude, is_available, verification_status, created_at
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, 0, 'pending', ?)
                """,
                (
                    provider_id,
                    session["userId"],
                    business_name,
                    contact_phone,
                    json.dumps(services),
                    service_area_label,
                    coverage_radius_km,
                    lat,
                    lng,
                    utc_now().isoformat(),
                ),
            )
            conn.commit()
            row = conn.execute(
                "SELECT * FROM providers WHERE id = ?",
                (provider_id,),
            ).fetchone()
            return HTTPStatus.CREATED, {"provider": provider_row_to_dict(row)}
        finally:
            conn.close()

    def _update_own_provider(
        self, headers: dict[str, str], provider_id: str, body: bytes
    ) -> tuple[int, dict[str, Any]]:
        session, err = self._require_auth(headers)
        if err is not None:
            return err
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }

        conn = get_connection(self.db_path)
        try:
            existing = conn.execute(
                "SELECT * FROM providers WHERE id = ?",
                (provider_id,),
            ).fetchone()
            if existing is None:
                return HTTPStatus.NOT_FOUND, {
                    "code": "NOT_FOUND",
                    "message": "Provider not found.",
                }
            if existing["owner_user_id"] != session["userId"]:
                return HTTPStatus.FORBIDDEN, {
                    "code": "FORBIDDEN",
                    "message": "Access denied: cannot modify another provider profile.",
                }

            wants_available = payload.get("isAvailable")
            if (
                wants_available is True
                and existing["verification_status"] != "verified"
            ):
                return HTTPStatus.FORBIDDEN, {
                    "code": "VERIFICATION_REQUIRED",
                    "message": "Unverified providers cannot go online until approved by an admin.",
                }

            business_name = str(
                payload.get("businessName", existing["business_name"])
            ).strip()
            contact_phone = str(
                payload.get("contactPhone", existing["contact_phone"])
            ).strip()
            services = payload.get("services")
            services_json = (
                json.dumps(services)
                if isinstance(services, list) and services
                else existing["supported_services"]
            )
            service_area_label = str(
                payload.get("serviceAreaLabel", existing["service_area_label"])
            ).strip()
            coverage_radius_km = float(
                payload.get("coverageRadiusKm", existing["coverage_radius_km"])
            )
            lat = payload.get("lat", existing["latitude"])
            lng = payload.get("lng", existing["longitude"])
            is_available = (
                int(bool(wants_available))
                if wants_available is not None
                else existing["is_available"]
            )

            conn.execute(
                """
                UPDATE providers
                SET business_name = ?, contact_phone = ?, supported_services = ?,
                    service_area_label = ?, coverage_radius_km = ?,
                    latitude = ?, longitude = ?, is_available = ?
                WHERE id = ?
                """,
                (
                    business_name,
                    contact_phone,
                    services_json,
                    service_area_label,
                    coverage_radius_km,
                    lat,
                    lng,
                    is_available,
                    provider_id,
                ),
            )
            conn.commit()
            row = conn.execute(
                "SELECT * FROM providers WHERE id = ?",
                (provider_id,),
            ).fetchone()
            return HTTPStatus.OK, {"provider": provider_row_to_dict(row)}
        finally:
            conn.close()

    def _admin_list_providers(
        self, headers: dict[str, str]
    ) -> tuple[int, dict[str, Any]]:
        _, err = self._require_admin(headers)
        if err is not None:
            return err
        conn = get_connection(self.db_path)
        try:
            rows = conn.execute(
                """
                SELECT p.*, u.email AS owner_email, u.full_name AS owner_name
                FROM providers p
                JOIN users u ON u.id = p.owner_user_id
                ORDER BY p.created_at DESC
                """
            ).fetchall()
            return HTTPStatus.OK, {
                "providers": [provider_row_to_dict(r) for r in rows],
            }
        finally:
            conn.close()

    def _admin_overview(
        self, headers: dict[str, str]
    ) -> tuple[int, dict[str, Any]]:
        _, err = self._require_admin(headers)
        if err is not None:
            return err
        conn = get_connection(self.db_path)
        try:
            drivers_count = conn.execute(
                "SELECT COUNT(*) FROM users WHERE role = 'driver'"
            ).fetchone()[0]
            mechanics_count = conn.execute(
                "SELECT COUNT(*) FROM providers"
            ).fetchone()[0]
            pending_count = conn.execute(
                "SELECT COUNT(*) FROM providers WHERE verification_status = 'pending'"
            ).fetchone()[0]
            verified_count = conn.execute(
                "SELECT COUNT(*) FROM providers WHERE verification_status = 'verified'"
            ).fetchone()[0]
            return HTTPStatus.OK, {
                "driversCount": drivers_count,
                "providersCount": mechanics_count,
                "pendingProvidersCount": pending_count,
                "verifiedProvidersCount": verified_count,
            }
        finally:
            conn.close()

    def _admin_verify_provider(
        self, headers: dict[str, str], provider_id: str, body: bytes
    ) -> tuple[int, dict[str, Any]]:
        _, err = self._require_admin(headers)
        if err is not None:
            return err
        payload = self._parse_json(body)
        if payload is None:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_JSON",
                "message": "Request body must be valid JSON.",
            }
        status = str(payload.get("verificationStatus", "")).strip()
        if status not in VALID_VERIFICATION_STATUSES:
            return HTTPStatus.BAD_REQUEST, {
                "code": "INVALID_STATUS",
                "message": "verificationStatus must be pending, verified, rejected, or suspended.",
            }

        conn = get_connection(self.db_path)
        try:
            existing = conn.execute(
                "SELECT * FROM providers WHERE id = ?",
                (provider_id,),
            ).fetchone()
            if existing is None:
                return HTTPStatus.NOT_FOUND, {
                    "code": "NOT_FOUND",
                    "message": "Provider not found.",
                }

            next_available = 0 if status != "verified" else existing["is_available"]
            conn.execute(
                """
                UPDATE providers
                SET verification_status = ?, is_available = ?
                WHERE id = ?
                """,
                (status, next_available, provider_id),
            )
            conn.commit()
            row = conn.execute(
                """
                SELECT p.*, u.email AS owner_email, u.full_name AS owner_name
                FROM providers p
                JOIN users u ON u.id = p.owner_user_id
                WHERE p.id = ?
                """,
                (provider_id,),
            ).fetchone()
            return HTTPStatus.OK, {"provider": provider_row_to_dict(row)}
        finally:
            conn.close()


def make_handler(app: BackendApp) -> type[BaseHTTPRequestHandler]:
    cors_origin = os.environ.get("BB_CORS_ORIGIN", "*").strip() or "*"

    class Handler(BaseHTTPRequestHandler):
        def _send_cors_headers(self) -> None:
            self.send_header("Access-Control-Allow-Origin", cors_origin)
            self.send_header(
                "Access-Control-Allow-Headers",
                "Authorization, Content-Type",
            )
            self.send_header(
                "Access-Control-Allow-Methods",
                "GET, POST, PATCH, DELETE, OPTIONS",
            )

        def _write_json(self, status_code: int, payload: dict[str, Any]) -> None:
            encoded = json.dumps(payload).encode("utf-8")
            self.send_response(status_code)
            self._send_cors_headers()
            self.send_header("Content-Type", "application/json; charset=utf-8")
            self.send_header("Content-Length", str(len(encoded)))
            self.end_headers()
            self.wfile.write(encoded)

        def do_OPTIONS(self) -> None:
            self.send_response(HTTPStatus.NO_CONTENT)
            self._send_cors_headers()
            self.end_headers()

        def _dispatch(self, method: str) -> None:
            length = int(self.headers.get("Content-Length", "0") or "0")
            body = self.rfile.read(length) if length > 0 else b""
            status, payload = app.handle_request(
                method=method,
                path=self.path,
                headers={k: v for k, v in self.headers.items()},
                body=body,
            )
            self._write_json(status, payload)

        def do_GET(self) -> None:
            self._dispatch("GET")

        def do_POST(self) -> None:
            self._dispatch("POST")

        def do_PATCH(self) -> None:
            self._dispatch("PATCH")

        def log_message(self, format: str, *args: Any) -> None:
            pass

    return Handler


def main(argv: list[str] | None = None) -> int:
    default_port = int(os.environ.get("PORT", "8081"))
    default_host = os.environ.get(
        "HOST",
        "0.0.0.0" if os.environ.get("PORT") else "127.0.0.1",
    )
    parser = argparse.ArgumentParser(description="Run BreakdownBuddy backend API server.")
    parser.add_argument("--host", default=default_host)
    parser.add_argument("--port", type=int, default=default_port)
    parser.add_argument("--db-path", default=str(DEFAULT_DB_PATH))
    args = parser.parse_args(argv)

    app = BackendApp(db_path=args.db_path)
    server = ThreadingHTTPServer((args.host, args.port), make_handler(app))
    print(f"BreakdownBuddy backend listening on http://{args.host}:{args.port}")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
