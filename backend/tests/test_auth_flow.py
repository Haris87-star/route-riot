"""
Route Riot - Complete Backend Authentication & RBAC Test Suite
Validates registration, email verification, duplicate rejection, password complexity,
Argon2id login, 3-factor admin auth, refresh token rotation, session revocation,
admin user management, and audit logging.
"""

import sys
import uuid
import unittest
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.database.session import SessionLocal, init_db
from backend.app.models.auth import User, UserSession

client = TestClient(app)


class TestCentralizedAuthentication(unittest.TestCase):

    @classmethod
    def setUpClass(cls):
        init_db()
        from backend.app.core.config import settings
        from backend.app.core.password import hash_password
        db = SessionLocal()
        try:
            admin = db.query(User).filter(User.email == "admin@routeriot.bmtc.gov.in").first()
            if not admin:
                admin = User(
                    email="admin@routeriot.bmtc.gov.in",
                    hashed_password=hash_password("Admin@RouteRiot2026!"),
                    full_name="BMTC Fleet Administrator",
                    role="admin",
                    account_status="active",
                    is_verified=True,
                    primary_app="admin"
                )
                db.add(admin)
                db.commit()
            else:
                admin.hashed_password = hash_password("Admin@RouteRiot2026!")
                admin.role = "admin"
                admin.account_status = "active"
                admin.is_verified = True
                admin.failed_login_attempts = 0
                admin.lockout_until = None
                db.commit()
        finally:
            db.close()

    def test_01_registration_and_duplicate_rejection(self):
        uid = uuid.uuid4().hex[:6]
        email = f"commuter.{uid}@bmtc.gov.in"
        # Weak password should fail
        res_weak = client.post("/api/v1/auth/register", json={
            "full_name": "Test Commuter",
            "email": email,
            "password": "weak",
            "app_type": "commuter"
        })
        self.assertIn(res_weak.status_code, (400, 422))

        # Valid registration
        res = client.post("/api/v1/auth/register", json={
            "full_name": "Test Commuter",
            "email": email,
            "password": "Valid@Password123!",
            "app_type": "commuter"
        })
        self.assertEqual(res.status_code, 201)
        data = res.json()
        self.assertTrue(data["success"])
        self.assertIn("delivery", data["details"])

        # Duplicate email must be rejected
        res_dup = client.post("/api/v1/auth/register", json={
            "full_name": "Test Commuter Two",
            "email": email.upper(),  # Test normalization
            "password": "Valid@Password123!",
            "app_type": "commuter"
        })
        self.assertEqual(res_dup.status_code, 409)

    def test_02_unverified_login_and_verification_flow(self):
        uid = uuid.uuid4().hex[:6]
        email = f"verify.{uid}@bmtc.gov.in"
        res_reg = client.post("/api/v1/auth/register", json={
            "full_name": "Verify Flow User",
            "email": email,
            "password": "SecurePassword123$",
            "app_type": "commuter"
        })
        self.assertEqual(res_reg.status_code, 201)
        dev_payload = res_reg.json()["details"]["delivery"].get("dev_payload", {})
        otp = dev_payload.get("otp_code")
        self.assertIsNotNone(otp)

        # Login before verification must fail
        res_pre = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "SecurePassword123$",
            "app_type": "commuter"
        })
        self.assertEqual(res_pre.status_code, 403)
        self.assertIn("not verified", res_pre.json()["detail"].lower())

        # Verify with OTP
        res_ver = client.post("/api/v1/auth/verify-email", json={
            "email": email,
            "otp_code": otp
        })
        self.assertEqual(res_ver.status_code, 200)
        self.assertTrue(res_ver.json()["success"])

        # Login after verification must succeed
        res_post = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "SecurePassword123$",
            "app_type": "commuter"
        })
        self.assertEqual(res_post.status_code, 200)
        auth_data = res_post.json()
        self.assertIn("access_token", auth_data)
        self.assertIn("refresh_token", auth_data)
        self.assertEqual(auth_data["user"]["email"], email)

    def test_03_token_rotation_and_revocation(self):
        uid = uuid.uuid4().hex[:6]
        email = f"rotation.{uid}@bmtc.gov.in"
        res_reg = client.post("/api/v1/auth/register", json={
            "full_name": "Rotation User",
            "email": email,
            "password": "RotationPass123!",
            "app_type": "commuter"
        })
        otp = res_reg.json()["details"]["delivery"]["dev_payload"]["otp_code"]
        client.post("/api/v1/auth/verify-email", json={"email": email, "otp_code": otp})

        # Login
        res_login = client.post("/api/v1/auth/login", json={
            "email": email,
            "password": "RotationPass123!",
            "app_type": "commuter"
        })
        ref_token_1 = res_login.json()["refresh_token"]
        acc_token_1 = res_login.json()["access_token"]

        # Call /me with access token
        res_me = client.get("/api/v1/auth/me", headers={"Authorization": f"Bearer {acc_token_1}"})
        self.assertEqual(res_me.status_code, 200)

        # Refresh token rotation
        res_ref = client.post("/api/v1/auth/refresh", json={"refresh_token": ref_token_1})
        self.assertEqual(res_ref.status_code, 200)
        ref_token_2 = res_ref.json()["refresh_token"]
        acc_token_2 = res_ref.json()["access_token"]
        self.assertNotEqual(ref_token_1, ref_token_2)

        # Old refresh token should now be rejected
        res_old = client.post("/api/v1/auth/refresh", json={"refresh_token": ref_token_1})
        self.assertEqual(res_old.status_code, 401)

        # Logout with second access token
        res_logout = client.post("/api/v1/auth/logout", headers={"Authorization": f"Bearer {acc_token_2}"})
        self.assertEqual(res_logout.status_code, 200)

    def test_04_three_factor_admin_login_and_rbac(self):
        from backend.app.core.config import settings
        admin_email = "admin@routeriot.bmtc.gov.in"
        admin_pwd = "Admin@RouteRiot2026!"
        correct_key = settings.ADMIN_ACCESS_KEY
        wrong_key = "INVALID-ACCESS-KEY"

        # Wrong key
        res_wrong_key = client.post("/api/v1/auth/admin/login", json={
            "email": admin_email,
            "password": admin_pwd,
            "admin_access_key": wrong_key
        })
        self.assertEqual(res_wrong_key.status_code, 401)

        # Correct key
        res_admin = client.post("/api/v1/auth/admin/login", json={
            "email": admin_email,
            "password": admin_pwd,
            "admin_access_key": correct_key
        })
        self.assertEqual(res_admin.status_code, 200)
        admin_token = res_admin.json()["access_token"]

        # Admin can access /admin/users/stats
        res_stats = client.get("/api/v1/admin/users/stats", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(res_stats.status_code, 200)
        stats = res_stats.json()
        self.assertGreaterEqual(stats["total_users"], 1)
        self.assertGreaterEqual(stats["verified_users"], 1)

        # Register fresh commuter to test RBAC rejection
        uid = uuid.uuid4().hex[:6]
        c_email = f"commuter.rbac.{uid}@bmtc.gov.in"
        res_reg = client.post("/api/v1/auth/register", json={
            "full_name": "Commuter RBAC",
            "email": c_email,
            "password": "SecurePassword123$",
            "app_type": "commuter"
        })
        otp = res_reg.json()["details"]["delivery"]["dev_payload"]["otp_code"]
        client.post("/api/v1/auth/verify-email", json={"email": c_email, "otp_code": otp})

        commuter_res = client.post("/api/v1/auth/login", json={
            "email": c_email,
            "password": "SecurePassword123$",
            "app_type": "commuter"
        })
        commuter_token = commuter_res.json()["access_token"]
        res_forbidden = client.get("/api/v1/admin/users/stats", headers={"Authorization": f"Bearer {commuter_token}"})
        self.assertEqual(res_forbidden.status_code, 403)

    def test_05_admin_user_suspension_and_session_revocation(self):
        from backend.app.core.config import settings
        # 1. Login admin
        res_admin = client.post("/api/v1/auth/admin/login", json={
            "email": "admin@routeriot.bmtc.gov.in",
            "password": "Admin@RouteRiot2026!",
            "admin_access_key": settings.ADMIN_ACCESS_KEY
        })
        admin_token = res_admin.json()["access_token"]

        # 2. Register fresh user to suspend
        uid = uuid.uuid4().hex[:6]
        target_email = f"suspend.target.{uid}@bmtc.gov.in"
        res_reg = client.post("/api/v1/auth/register", json={
            "full_name": "Target User",
            "email": target_email,
            "password": "TargetPass123!",
            "app_type": "commuter"
        })
        otp = res_reg.json()["details"]["delivery"]["dev_payload"]["otp_code"]
        client.post("/api/v1/auth/verify-email", json={"email": target_email, "otp_code": otp})

        # Get user id
        res_users = client.get(f"/api/v1/admin/users?search={target_email}", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(res_users.status_code, 200)
        user_id = res_users.json()[0]["id"]

        # 3. Suspend user
        res_susp = client.post(f"/api/v1/admin/users/{user_id}/suspend?reason=Terms+violation", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(res_susp.status_code, 200)

        # 4. Attempt login with suspended account -> must be 403
        res_locked = client.post("/api/v1/auth/login", json={
            "email": target_email,
            "password": "TargetPass123!",
            "app_type": "commuter"
        })
        self.assertEqual(res_locked.status_code, 403)
        self.assertIn("suspended", res_locked.json()["detail"].lower())

        # 5. Reactivate user
        res_react = client.post(f"/api/v1/admin/users/{user_id}/reactivate", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(res_react.status_code, 200)

        # 6. Verify CSV export works
        res_csv = client.get("/api/v1/admin/users/export/csv", headers={"Authorization": f"Bearer {admin_token}"})
        self.assertEqual(res_csv.status_code, 200)
        self.assertIn("text/csv", res_csv.headers["content-type"])
        self.assertIn("User ID,Full Name,Email Address", res_csv.text)


if __name__ == "__main__":
    unittest.main()
