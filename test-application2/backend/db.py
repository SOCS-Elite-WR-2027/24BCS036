"""SQLite persistence, scrypt password hashing, and HMAC session helpers for BreakdownBuddy."""

from __future__ import annotations

import hashlib
import hmac
import json
import os
import secrets
import sqlite3
import uuid
from datetime import datetime, timedelta, timezone
from pathlib import Path
from typing import Any

DEFAULT_DB_PATH = Path(
    os.environ.get("BB_DB_PATH", "").strip()
    or str(Path(__file__).resolve().parent / "breakdown_buddy.db")
)
DEFAULT_SECRET_PATH = Path(__file__).resolve().parent / ".auth_secret"

VALID_ROLES = ("driver", "provider", "admin")
VALID_VERIFICATION_STATUSES = ("pending", "verified", "rejected", "suspended")


def utc_now() -> datetime:
    return datetime.now(timezone.utc)


def get_connection(db_path: str | Path = DEFAULT_DB_PATH) -> sqlite3.Connection:
    Path(db_path).parent.mkdir(parents=True, exist_ok=True)
    conn = sqlite3.connect(str(db_path), check_same_thread=False)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn


def init_db(db_path: str | Path = DEFAULT_DB_PATH) -> None:
    conn = get_connection(db_path)
    try:
        conn.executescript(
            """
            CREATE TABLE IF NOT EXISTS users (
              id TEXT PRIMARY KEY,
              full_name TEXT NOT NULL,
              email TEXT NOT NULL UNIQUE,
              password_hash TEXT NOT NULL,
              role TEXT NOT NULL CHECK (role IN ('driver', 'provider', 'admin')),
              phone TEXT,
              created_at TEXT NOT NULL
            );

            CREATE TABLE IF NOT EXISTS sessions (
              token_id TEXT PRIMARY KEY,
              user_id TEXT NOT NULL REFERENCES users(id) ON DELETE CASCADE,
              expires_at TEXT NOT NULL,
              revoked INTEGER NOT NULL DEFAULT 0,
              created_at TEXT NOT NULL
            );
            CREATE INDEX IF NOT EXISTS idx_sessions_user ON sessions(user_id);

            CREATE TABLE IF NOT EXISTS providers (
              id TEXT PRIMARY KEY,
              owner_user_id TEXT NOT NULL UNIQUE REFERENCES users(id) ON DELETE RESTRICT,
              business_name TEXT NOT NULL,
              contact_phone TEXT NOT NULL,
              supported_services TEXT NOT NULL,
              service_area_label TEXT NOT NULL,
              coverage_radius_km REAL NOT NULL CHECK (coverage_radius_km > 0),
              latitude REAL,
              longitude REAL,
              is_available INTEGER NOT NULL DEFAULT 0,
              verification_status TEXT NOT NULL DEFAULT 'pending'
                CHECK (verification_status IN ('pending', 'verified', 'rejected', 'suspended')),
              created_at TEXT NOT NULL
            );
            """
        )
        conn.commit()
    finally:
        conn.close()


def hash_password(password: str, *, salt: bytes | None = None) -> str:
    if len(password) < 8:
        raise ValueError("Password must be at least 8 characters long.")
    raw_salt = salt or secrets.token_bytes(16)
    derived = hashlib.scrypt(
        password.encode("utf-8"),
        salt=raw_salt,
        n=2**14,
        r=8,
        p=1,
        dklen=32,
    )
    return f"scrypt${raw_salt.hex()}${derived.hex()}"


def verify_password(password: str, stored_hash: str) -> bool:
    try:
        scheme, salt_hex, hash_hex = stored_hash.split("$", 2)
        if scheme != "scrypt":
            return False
        raw_salt = bytes.fromhex(salt_hex)
        expected = bytes.fromhex(hash_hex)
    except (ValueError, TypeError):
        return False

    actual = hashlib.scrypt(
        password.encode("utf-8"),
        salt=raw_salt,
        n=2**14,
        r=8,
        p=1,
        dklen=len(expected),
    )
    return hmac.compare_digest(actual, expected)


def load_or_create_secret(secret_path: str | Path = DEFAULT_SECRET_PATH) -> bytes:
    env_secret = os.environ.get("BB_AUTH_SECRET", "").strip()
    if env_secret:
        return env_secret.encode("utf-8")
    path = Path(secret_path)
    if path.exists():
        data = path.read_text(encoding="utf-8").strip()
        if data:
            return data.encode("utf-8")
    generated = secrets.token_hex(32)
    path.write_text(generated, encoding="utf-8")
    return generated.encode("utf-8")


def sign_token(token_id: str, secret: bytes) -> str:
    sig = hmac.new(secret, token_id.encode("utf-8"), hashlib.sha256).hexdigest()
    return f"{token_id}.{sig}"


def verify_signed_token(token: str, secret: bytes) -> str | None:
    if "." not in token:
        return None
    token_id, sig = token.rsplit(".", 1)
    if not token_id or not sig:
        return None
    expected_sig = hmac.new(secret, token_id.encode("utf-8"), hashlib.sha256).hexdigest()
    if not hmac.compare_digest(sig, expected_sig):
        return None
    return token_id


def create_session(
    conn: sqlite3.Connection,
    *,
    user_id: str,
    secret: bytes,
    ttl_hours: int = 8,
) -> tuple[str, str]:
    token_id = f"tok_{uuid.uuid4().hex}"
    now = utc_now()
    expires_at = (now + timedelta(hours=ttl_hours)).isoformat()
    conn.execute(
        """
        INSERT INTO sessions (token_id, user_id, expires_at, revoked, created_at)
        VALUES (?, ?, ?, 0, ?)
        """,
        (token_id, user_id, expires_at, now.isoformat()),
    )
    conn.commit()
    return sign_token(token_id, secret), expires_at


def authenticate_token(
    conn: sqlite3.Connection,
    *,
    token: str,
    secret: bytes,
) -> dict[str, Any] | None:
    token_id = verify_signed_token(token, secret)
    if token_id is None:
        return None
    row = conn.execute(
        """
        SELECT s.token_id, s.expires_at, s.revoked,
               u.id AS user_id, u.email, u.full_name, u.role
        FROM sessions s
        JOIN users u ON u.id = s.user_id
        WHERE s.token_id = ?
        """,
        (token_id,),
    ).fetchone()
    if row is None or row["revoked"]:
        return None
    expires_at = datetime.fromisoformat(row["expires_at"])
    if utc_now() > expires_at:
        return None
    return {
        "tokenId": row["token_id"],
        "userId": row["user_id"],
        "email": row["email"],
        "fullName": row["full_name"],
        "role": row["role"],
        "expiresAt": row["expires_at"],
    }


def provider_row_to_dict(row: sqlite3.Row) -> dict[str, Any]:
    services = json.loads(row["supported_services"])
    result: dict[str, Any] = {
        "id": row["id"],
        "ownerUserId": row["owner_user_id"],
        "businessName": row["business_name"],
        "contactPhone": row["contact_phone"],
        "services": services,
        "serviceAreaLabel": row["service_area_label"],
        "coverageRadiusKm": row["coverage_radius_km"],
        "lat": row["latitude"],
        "lng": row["longitude"],
        "isAvailable": bool(row["is_available"]),
        "verificationStatus": row["verification_status"],
        "createdAt": row["created_at"],
    }
    if "owner_email" in row.keys():
        result["ownerEmail"] = row["owner_email"]
    if "owner_name" in row.keys():
        result["ownerName"] = row["owner_name"]
    return result
