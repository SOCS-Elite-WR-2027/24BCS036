"""Secure CLI provisioning for the initial BreakdownBuddy Admin account.

Never hardcodes admin credentials or exposes them in frontend code.
"""

from __future__ import annotations

import argparse
import getpass
import os
import re
import sys
import uuid
from pathlib import Path

from db import DEFAULT_DB_PATH, get_connection, hash_password, init_db, utc_now

EMAIL_RE = re.compile(r"^[^@\s]+@[^@\s]+\.[^@\s]+$")


def validate_admin_password(password: str) -> None:
    if len(password) < 8:
        raise ValueError("Admin password must be at least 8 characters.")
    has_upper = any(c.isupper() for c in password)
    has_lower = any(c.islower() for c in password)
    has_digit = any(c.isdigit() for c in password)
    if not (has_upper and has_lower and has_digit):
        raise ValueError(
            "Admin password must include uppercase, lowercase, and a digit."
        )


def provision_admin(
    *,
    email: str,
    full_name: str,
    password: str,
    db_path: str | Path = DEFAULT_DB_PATH,
    rotate_password: bool = False,
) -> tuple[str, str]:
    normalized_email = email.strip().lower()
    if not EMAIL_RE.match(normalized_email):
        raise ValueError("Enter a valid admin email address.")
    if len(full_name.strip()) < 2:
        raise ValueError("Admin full name must be at least 2 characters.")
    validate_admin_password(password)

    init_db(db_path)
    conn = get_connection(db_path)
    try:
        existing = conn.execute(
            "SELECT id, role FROM users WHERE email = ?",
            (normalized_email,),
        ).fetchone()

        password_hash = hash_password(password)
        if existing is not None:
            if existing["role"] != "admin":
                raise ValueError(
                    f"Account '{normalized_email}' exists with role '{existing['role']}', not 'admin'."
                )
            if not rotate_password:
                raise ValueError(
                    f"Admin '{normalized_email}' already exists. Pass --rotate-password to update."
                )
            conn.execute(
                "UPDATE users SET full_name = ?, password_hash = ? WHERE id = ?",
                (full_name.strip(), password_hash, existing["id"]),
            )
            conn.commit()
            return existing["id"], "updated"

        user_id = f"adm_{uuid.uuid4().hex[:12]}"
        conn.execute(
            """
            INSERT INTO users (id, full_name, email, password_hash, role, created_at)
            VALUES (?, ?, ?, ?, 'admin', ?)
            """,
            (user_id, full_name.strip(), normalized_email, password_hash, utc_now().isoformat()),
        )
        conn.commit()
        return user_id, "created"
    finally:
        conn.close()


def _read_password(args: argparse.Namespace) -> str:
    if args.password_stdin:
        return sys.stdin.read().rstrip("\r\n")
    env_pw = os.environ.get("BB_ADMIN_PASSWORD", "")
    if env_pw:
        return env_pw
    pw = getpass.getpass("Admin password: ")
    confirm = getpass.getpass("Confirm admin password: ")
    if pw != confirm:
        raise ValueError("Passwords do not match.")
    return pw


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Provision or rotate a BreakdownBuddy Admin account."
    )
    parser.add_argument("--email", required=True, help="Admin email address")
    parser.add_argument("--full-name", default="System Administrator", help="Admin display name")
    parser.add_argument(
        "--db-path",
        default=str(DEFAULT_DB_PATH),
        help="Path to SQLite database file",
    )
    parser.add_argument(
        "--password-stdin",
        action="store_true",
        help="Read admin password from stdin (for automation/CI)",
    )
    parser.add_argument(
        "--rotate-password",
        action="store_true",
        help="Update password if the admin account already exists",
    )
    args = parser.parse_args(argv)

    try:
        password = _read_password(args)
        user_id, action = provision_admin(
            email=args.email,
            full_name=args.full_name,
            password=password,
            db_path=args.db_path,
            rotate_password=args.rotate_password,
        )
        print(f"Admin account {action}: id={user_id} email={args.email.strip().lower()}")
        return 0
    except ValueError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    raise SystemExit(main())
