"""
Route Riot - Administrator Provisioning & Key Management CLI
Allows operators to securely provision initial administrators, rotate administrator
access keys, and inspect user statistics directly on the server.
"""

import os
import sys
import hashlib
import argparse
import secrets
from datetime import datetime, timezone
from backend.app.database.session import SessionLocal, init_db
from backend.app.models.auth import User, AdminAuditLog
from backend.app.core.password import hash_password, validate_password_strength
from backend.app.core.config import settings


def provision_admin(email: str, full_name: str, password: str, admin_key: str = None):
    """Provisions a secure administrator account directly on the server."""
    init_db()
    db = SessionLocal()
    try:
        norm_email = email.lower().strip()
        is_strong, err = validate_password_strength(password)
        if not is_strong:
            print(f"[ERROR] Weak password: {err}")
            sys.exit(1)

        user = db.query(User).filter(User.email == norm_email).first()
        hashed_pwd = hash_password(password)
        now = datetime.now(timezone.utc)

        if user:
            user.full_name = full_name.strip()
            user.hashed_password = hashed_pwd
            user.role = "admin"
            user.account_status = "active"
            user.is_verified = True
            user.failed_login_attempts = 0
            user.lockout_until = None
            action = "UPDATED_TO_ADMIN"
            print(f"[SUCCESS] Existing user {norm_email} elevated to administrator.")
        else:
            user = User(
                full_name=full_name.strip(),
                email=norm_email,
                hashed_password=hashed_pwd,
                role="admin",
                account_status="active",
                is_verified=True,
                primary_app="admin",
            )
            db.add(user)
            action = "PROVISIONED_ADMIN"
            print(f"[SUCCESS] New administrator {norm_email} provisioned.")

        db.flush()

        audit = AdminAuditLog(
            admin_id=user.id,
            admin_email=norm_email,
            action=action,
            target_resource=f"user:{user.id}",
            details_json=f'{{"role": "admin", "provisioned_at": "{now.isoformat()}"}}',
            ip_address="127.0.0.1 (CLI)",
        )
        db.add(audit)
        db.commit()

        key_to_use = admin_key or settings.ADMIN_ACCESS_KEY
        print("=" * 60)
        print("ADMINISTRATOR ACCOUNT READY FOR SECURE LOGIN")
        print(f"Email:            {norm_email}")
        print(f"Full Name:        {user.full_name}")
        print(f"Role:             {user.role}")
        print(f"Status:           {user.account_status}")
        print(f"Admin Access Key: {key_to_use}")
        print("=" * 60)
        print("Keep the Admin Access Key confidential. It is required along with password for Route Riot Admin login.")
    finally:
        db.close()


def rotate_admin_key(custom_key: str = None):
    """Generates a new cryptographically secure administrator access key."""
    new_key = custom_key or f"RR-ADMIN-KEY-{secrets.token_hex(16).upper()}"
    print("=" * 60)
    print("NEW ADMINISTRATOR ACCESS KEY GENERATED")
    print(f"New Key: {new_key}")
    print("=" * 60)
    print("To activate this key in the backend environment, update .env with:")
    print(f"ADMIN_ACCESS_KEY={new_key}")
    print("=" * 60)


def rotate_legacy_admin_key():
    """
    Safely rotates the legacy ADMIN_API_KEY in the root .env without displaying the secret in logs.
    Preserves all other existing environment variables and values.
    """
    env_path = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", "..", ".env"))
    if not os.path.exists(env_path):
        print("[ERROR] Root .env file not found.")
        return

    new_key = f"RR-LEGACY-KEY-{secrets.token_hex(20)}"
    key_hash = hashlib.sha256(new_key.encode("utf-8")).hexdigest()

    with open(env_path, "r", encoding="utf-8") as f:
        lines = f.readlines()

    replaced = False
    new_lines = []
    for line in lines:
        if line.strip().startswith("ADMIN_API_KEY="):
            new_lines.append(f"ADMIN_API_KEY={new_key}\n")
            replaced = True
        else:
            new_lines.append(line)

    if not replaced:
        new_lines.append(f"ADMIN_API_KEY={new_key}\n")

    with open(env_path, "w", encoding="utf-8") as f:
        f.writelines(new_lines)

    print("=" * 64)
    print("LEGACY ADMIN_API_KEY ROTATED SUCCESSFULLY IN ROOT .env")
    print(f"Key SHA-256 Fingerprint: {key_hash[:16]}...{key_hash[-8:]}")
    print("=" * 64)
    print("[SECURITY NOTICE] The secret was written directly to .env and NOT exposed in terminal logs.")
    print("[DEPRECATION] ADMIN_API_KEY is legacy & deprecated. All administrator operations")
    print("now require centralized JWT Bearer authentication with require_admin role validation.")
    print("=" * 64)


def list_admins():
    """Lists all active administrators in the database."""
    init_db()
    db = SessionLocal()
    try:
        admins = db.query(User).filter(User.role == "admin", User.account_status != "deleted").all()
        print(f"Found {len(admins)} registered administrator(s):")
        for a in admins:
            print(f" - ID: {a.id} | Name: {a.full_name} | Email: {a.email} | Status: {a.account_status} | Verified: {a.is_verified}")
    finally:
        db.close()


def main():
    parser = argparse.ArgumentParser(description="Route Riot Auth CLI")
    subparsers = parser.add_subparsers(dest="command")

    # provision-admin
    p_admin = subparsers.add_parser("provision-admin", help="Provision an administrator account")
    p_admin.add_argument("--email", required=True, help="Admin email address")
    p_admin.add_argument("--name", required=True, help="Admin full name")
    p_admin.add_argument("--password", required=True, help="Strong password")
    p_admin.add_argument("--admin-key", help="Optional custom admin access key")

    # rotate-admin-key
    p_rot = subparsers.add_parser("rotate-admin-key", help="Rotate administrator access key")
    p_rot.add_argument("--key", help="Optional specific key to set")

    # rotate-legacy-admin-key
    subparsers.add_parser("rotate-legacy-admin-key", help="Safely rotate legacy ADMIN_API_KEY in .env without printing secret")

    # list-admins
    subparsers.add_parser("list-admins", help="List registered administrators")

    args = parser.parse_args()
    if args.command == "provision-admin":
        provision_admin(args.email, args.name, args.password, args.admin_key)
    elif args.command == "rotate-admin-key":
        rotate_admin_key(args.key)
    elif args.command == "rotate-legacy-admin-key":
        rotate_legacy_admin_key()
    elif args.command == "list-admins":
        list_admins()
    else:
        parser.print_help()


if __name__ == "__main__":
    main()
