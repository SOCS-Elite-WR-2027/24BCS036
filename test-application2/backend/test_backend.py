"""Backend integration tests for admin provisioning, RBAC, and provider verification."""

from __future__ import annotations

import json
import sys
import tempfile
import threading
import unittest
import urllib.error
import urllib.request
from http.server import ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

from provision_admin import provision_admin
from server import BackendApp, make_handler


class BackendAuthAndAdminTest(unittest.TestCase):
    def setUp(self) -> None:
        self.tmp = tempfile.TemporaryDirectory()
        self.db_path = Path(self.tmp.name) / "test.db"
        self.secret_path = Path(self.tmp.name) / ".secret"
        self.app = BackendApp(db_path=self.db_path, secret_path=self.secret_path)

    def tearDown(self) -> None:
        self.tmp.cleanup()

    def _req(
        self,
        method: str,
        path: str,
        *,
        body: dict | None = None,
        token: str | None = None,
    ) -> tuple[int, dict]:
        headers: dict[str, str] = {}
        if token:
            headers["Authorization"] = f"Bearer {token}"
        raw = json.dumps(body).encode("utf-8") if body is not None else b""
        return self.app.handle_request(
            method=method,
            path=path,
            headers=headers,
            body=raw,
        )

    def test_provision_admin_rejects_weak_password(self) -> None:
        with self.assertRaises(ValueError):
            provision_admin(
                email="admin@breakdownbuddy.local",
                full_name="Root Admin",
                password="weak",
                db_path=self.db_path,
            )

    def test_self_register_admin_is_blocked(self) -> None:
        status, data = self._req(
            "POST",
            "/api/auth/register",
            body={
                "fullName": "Bad Actor",
                "email": "bad@example.com",
                "password": "Password123!",
                "role": "admin",
            },
        )
        self.assertEqual(status, 403)
        self.assertEqual(data["code"], "ADMIN_SELF_REGISTER_BLOCKED")

    def test_admin_login_rbac_provider_approval_and_logout(self) -> None:
        # 1. Provision admin securely via CLI function
        admin_id, action = provision_admin(
            email="admin@breakdownbuddy.local",
            full_name="System Admin",
            password="AdminPass123!",
            db_path=self.db_path,
        )
        self.assertEqual(action, "created")
        self.assertTrue(admin_id.startswith("adm_"))

        # 2. Register a driver and a provider
        st, drv = self._req(
            "POST",
            "/api/auth/register",
            body={
                "fullName": "Driver One",
                "email": "driver1@example.com",
                "password": "Password123!",
                "role": "driver",
            },
        )
        self.assertEqual(st, 201)
        driver_token = drv["token"]

        st, prv_user = self._req(
            "POST",
            "/api/auth/register",
            body={
                "fullName": "Mech One",
                "email": "mech1@example.com",
                "password": "Password123!",
                "role": "provider",
            },
        )
        self.assertEqual(st, 201)
        provider_token = prv_user["token"]

        # 3. Provider creates profile (starts pending)
        st, created_prv = self._req(
            "POST",
            "/api/providers",
            token=provider_token,
            body={
                "businessName": "QuickFix Garage",
                "contactPhone": "9876543210",
                "services": ["mechanic", "towing"],
                "serviceAreaLabel": "Central Zone",
                "coverageRadiusKm": 15,
            },
        )
        self.assertEqual(st, 201)
        provider_id = created_prv["provider"]["id"]
        self.assertEqual(created_prv["provider"]["verificationStatus"], "pending")

        # 4. Unverified provider cannot go online
        st, err_online = self._req(
            "PATCH",
            f"/api/providers/{provider_id}",
            token=provider_token,
            body={"isAvailable": True},
        )
        self.assertEqual(st, 403)
        self.assertEqual(err_online["code"], "VERIFICATION_REQUIRED")

        # 5. Driver and Provider cannot access Admin APIs
        for tok in (driver_token, provider_token):
            st_list, _ = self._req("GET", "/api/admin/providers", token=tok)
            self.assertEqual(st_list, 403)
            st_ver, _ = self._req(
                "PATCH",
                f"/api/admin/providers/{provider_id}/verification",
                token=tok,
                body={"verificationStatus": "verified"},
            )
            self.assertEqual(st_ver, 403)

        # 6. Admin logs in and approves provider
        st, adm_login = self._req(
            "POST",
            "/api/auth/login",
            body={
                "email": "admin@breakdownbuddy.local",
                "password": "AdminPass123!",
            },
        )
        self.assertEqual(st, 200)
        self.assertEqual(adm_login["user"]["role"], "admin")
        admin_token = adm_login["token"]

        st, adm_list = self._req("GET", "/api/admin/providers", token=admin_token)
        self.assertEqual(st, 200)
        self.assertEqual(len(adm_list["providers"]), 1)

        st, verified = self._req(
            "PATCH",
            f"/api/admin/providers/{provider_id}/verification",
            token=admin_token,
            body={"verificationStatus": "verified"},
        )
        self.assertEqual(st, 200)
        self.assertEqual(verified["provider"]["verificationStatus"], "verified")

        # 7. Provider sees updated verified status and can now go online
        st, prv_list = self._req("GET", "/api/providers", token=provider_token)
        self.assertEqual(st, 200)
        self.assertEqual(prv_list["providers"][0]["verificationStatus"], "verified")

        st, now_online = self._req(
            "PATCH",
            f"/api/providers/{provider_id}",
            token=provider_token,
            body={"isAvailable": True},
        )
        self.assertEqual(st, 200)
        self.assertTrue(now_online["provider"]["isAvailable"])

        # 8. Admin can suspend provider (forces offline)
        st, suspended = self._req(
            "PATCH",
            f"/api/admin/providers/{provider_id}/verification",
            token=admin_token,
            body={"verificationStatus": "suspended"},
        )
        self.assertEqual(st, 200)
        self.assertEqual(suspended["provider"]["verificationStatus"], "suspended")
        self.assertFalse(suspended["provider"]["isAvailable"])

        # 9. Admin logout revokes token
        st, _ = self._req("POST", "/api/auth/logout", token=admin_token)
        self.assertEqual(st, 200)
        st, _ = self._req("GET", "/api/admin/providers", token=admin_token)
        self.assertEqual(st, 401)

    def test_clean_db_admin_provisioning_and_duplicate_guard(self) -> None:
        uid, action = provision_admin(
            email="root@breakdownbuddy.local",
            full_name="Root Admin",
            password="StrongPass123",
            db_path=self.db_path,
        )
        self.assertEqual(action, "created")
        self.assertTrue(uid.startswith("adm_"))

        with self.assertRaises(ValueError):
            provision_admin(
                email="root@breakdownbuddy.local",
                full_name="Root Admin",
                password="NewPassword456",
                db_path=self.db_path,
                rotate_password=False,
            )

        uid2, action2 = provision_admin(
            email="root@breakdownbuddy.local",
            full_name="Root Admin",
            password="NewPassword456",
            db_path=self.db_path,
            rotate_password=True,
        )
        self.assertEqual(action2, "updated")
        self.assertEqual(uid, uid2)

        st_old, _ = self._req(
            "POST",
            "/api/auth/login",
            body={"email": "root@breakdownbuddy.local", "password": "StrongPass123"},
        )
        self.assertEqual(st_old, 401)

        st_new, _ = self._req(
            "POST",
            "/api/auth/login",
            body={"email": "root@breakdownbuddy.local", "password": "NewPassword456"},
        )
        self.assertEqual(st_new, 200)

    def test_sqlite_persistence_across_backend_restarts(self) -> None:
        provision_admin(
            email="admin@breakdownbuddy.local",
            full_name="Persist Admin",
            password="AdminPass123!",
            db_path=self.db_path,
        )
        _, mech = self._req(
            "POST",
            "/api/auth/register",
            body={
                "fullName": "Persist Mech",
                "email": "pmech@example.com",
                "password": "Password123!",
                "role": "provider",
            },
        )
        _, created = self._req(
            "POST",
            "/api/providers",
            token=mech["token"],
            body={
                "businessName": "Persist Garage",
                "contactPhone": "9876543210",
                "services": ["mechanic"],
                "serviceAreaLabel": "North",
                "coverageRadiusKm": 20,
            },
        )
        provider_id = created["provider"]["id"]

        _, adm = self._req(
            "POST",
            "/api/auth/login",
            body={
                "email": "admin@breakdownbuddy.local",
                "password": "AdminPass123!",
            },
        )
        self._req(
            "PATCH",
            f"/api/admin/providers/{provider_id}/verification",
            token=adm["token"],
            body={"verificationStatus": "verified"},
        )

        # Simulate full server restart with a brand new BackendApp instance
        restarted = BackendApp(db_path=self.db_path, secret_path=self.secret_path)
        st, me = restarted.handle_request(
            method="GET",
            path="/api/auth/me",
            headers={"Authorization": f"Bearer {adm['token']}"},
        )
        self.assertEqual(st, 200)
        self.assertEqual(me["user"]["role"], "admin")

        st, plist = restarted.handle_request(
            method="GET",
            path="/api/admin/providers",
            headers={"Authorization": f"Bearer {adm['token']}"},
        )
        self.assertEqual(st, 200)
        self.assertEqual(len(plist["providers"]), 1)
        self.assertEqual(plist["providers"][0]["verificationStatus"], "verified")

    def test_provider_approval_across_customer_admin_mechanic_http_sessions(self) -> None:
        provision_admin(
            email="admin@breakdownbuddy.local",
            full_name="HTTP Admin",
            password="AdminPass123!",
            db_path=self.db_path,
        )
        server = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(self.app))
        port = server.server_address[1]
        thread = threading.Thread(target=server.serve_forever, daemon=True)
        thread.start()
        base = f"http://127.0.0.1:{port}"

        def http_json(
            method: str,
            path: str,
            *,
            body: dict | None = None,
            token: str | None = None,
        ) -> tuple[int, dict]:
            headers = {"Content-Type": "application/json"}
            if token:
                headers["Authorization"] = f"Bearer {token}"
            data = json.dumps(body).encode("utf-8") if body is not None else None
            req = urllib.request.Request(
                f"{base}{path}", data=data, headers=headers, method=method
            )
            try:
                with urllib.request.urlopen(req, timeout=5) as resp:
                    return resp.status, json.loads(resp.read().decode("utf-8"))
            except urllib.error.HTTPError as err:
                return err.code, json.loads(err.read().decode("utf-8"))

        try:
            # Separate Customer, Mechanic, and Admin HTTP sessions
            _, cust = http_json(
                "POST",
                "/api/auth/register",
                body={
                    "fullName": "Customer HTTP",
                    "email": "cust@example.com",
                    "password": "Password123!",
                    "role": "driver",
                },
            )
            _, mech = http_json(
                "POST",
                "/api/auth/register",
                body={
                    "fullName": "Mech HTTP",
                    "email": "mech@example.com",
                    "password": "Password123!",
                    "role": "provider",
                },
            )
            _, adm = http_json(
                "POST",
                "/api/auth/login",
                body={
                    "email": "admin@breakdownbuddy.local",
                    "password": "AdminPass123!",
                },
            )

            _, prv = http_json(
                "POST",
                "/api/providers",
                token=mech["token"],
                body={
                    "businessName": "HTTP Garage",
                    "contactPhone": "9998887776",
                    "services": ["towing", "mechanic"],
                    "serviceAreaLabel": "Airport Road",
                    "coverageRadiusKm": 25,
                },
            )
            prv_id = prv["provider"]["id"]

            # Customer cannot see unverified mechanic
            _, cust_before = http_json("GET", "/api/providers", token=cust["token"])
            self.assertEqual(cust_before["providers"], [])

            # Admin approves mechanic
            st_app, _ = http_json(
                "PATCH",
                f"/api/admin/providers/{prv_id}/verification",
                token=adm["token"],
                body={"verificationStatus": "verified"},
            )
            self.assertEqual(st_app, 200)

            # Mechanic refreshes and goes online
            _, mech_view = http_json("GET", "/api/providers", token=mech["token"])
            self.assertEqual(mech_view["providers"][0]["verificationStatus"], "verified")
            st_on, _ = http_json(
                "PATCH",
                f"/api/providers/{prv_id}",
                token=mech["token"],
                body={"isAvailable": True},
            )
            self.assertEqual(st_on, 200)

            # Customer now discovers the verified, available mechanic
            _, cust_after = http_json("GET", "/api/providers", token=cust["token"])
            self.assertEqual(len(cust_after["providers"]), 1)
            self.assertEqual(cust_after["providers"][0]["businessName"], "HTTP Garage")
        finally:
            server.shutdown()
            server.server_close()

    def test_admin_bootstrap_once_then_locked(self) -> None:
        st, h1 = self._req("GET", "/health")
        self.assertEqual(st, 200)
        self.assertFalse(h1["adminProvisioned"])

        st, created = self._req(
            "POST",
            "/api/admin/bootstrap",
            body={
                "fullName": "Initial Admin",
                "email": "firstadmin@example.com",
                "password": "AdminPass123!",
            },
        )
        self.assertEqual(st, 201)
        self.assertEqual(created["user"]["role"], "admin")

        st, h2 = self._req("GET", "/health")
        self.assertEqual(st, 200)
        self.assertTrue(h2["adminProvisioned"])

        # Second bootstrap attempt must be blocked once an admin exists.
        st, second = self._req(
            "POST",
            "/api/admin/bootstrap",
            body={
                "fullName": "Second Admin",
                "email": "second@example.com",
                "password": "AdminPass123!",
            },
        )
        self.assertEqual(st, 403)
        self.assertEqual(second["code"], "ADMIN_ALREADY_PROVISIONED")


if __name__ == "__main__":
    unittest.main()
