"""
Route Riot - Administrator User Management & Telemetry Service
Provides live database-derived user analytics, audit logging, account suspension,
session revocation, and sanitized CSV exports for authorized administrators.
"""

import io
import csv
import json
from datetime import datetime, timedelta, timezone
from typing import Optional, List, Tuple
from fastapi import HTTPException, status
from sqlalchemy import func, or_
from sqlalchemy.orm import Session

from backend.app.models.auth import (
    User,
    UserSession,
    LoginActivity,
    AdminAuditLog,
)
from backend.app.schemas.auth import (
    AdminUserStatsResponse,
    UserResponse,
    SessionResponse,
    LoginActivityResponse,
    AdminUserDetailResponse,
)


class UserManagementService:

    @staticmethod
    def get_user_stats(db: Session) -> AdminUserStatsResponse:
        """
        Computes accurate real database-derived analytics across all registered users.
        Zero hardcoded or fabricated statistics.
        """
        now = datetime.now(timezone.utc)
        today_start = now.replace(hour=0, minute=0, second=0, microsecond=0)
        one_day_ago = now - timedelta(days=1)
        thirty_days_ago = now - timedelta(days=30)
        fifteen_mins_ago = now - timedelta(minutes=15)

        base_query = db.query(User).filter(User.account_status != "deleted")

        total_users = base_query.count()
        verified_users = base_query.filter(User.is_verified == True).count()
        unverified_users = base_query.filter(User.is_verified == False).count()
        suspended_accounts = base_query.filter(User.account_status == "suspended").count()
        new_today = base_query.filter(User.created_at >= today_start).count()

        # Active users based on verified recent activity window (15 mins for active session heartbeat)
        active_sessions = db.query(UserSession).filter(
            UserSession.is_revoked == False,
            UserSession.expires_at > now,
            UserSession.last_activity_at >= fifteen_mins_ago
        ).count()

        # Commuter vs Demo distinct user counts
        commuter_users = db.query(func.count(func.distinct(UserSession.user_id))).filter(
            UserSession.app_type == "commuter"
        ).scalar() or 0

        demo_users = db.query(func.count(func.distinct(UserSession.user_id))).filter(
            UserSession.app_type == "demo"
        ).scalar() or 0

        # Fallback to primary_app if no active session
        if commuter_users == 0 and total_users > 0:
            commuter_users = base_query.filter(User.primary_app == "commuter").count()
        if demo_users == 0 and total_users > 0:
            demo_users = base_query.filter(User.primary_app == "demo").count()

        # DAU / MAU: distinct users with recorded activity
        dau = db.query(func.count(func.distinct(User.id))).filter(
            User.account_status != "deleted",
            or_(User.last_activity_at >= one_day_ago, User.last_login_at >= one_day_ago)
        ).scalar() or 0

        mau = db.query(func.count(func.distinct(User.id))).filter(
            User.account_status != "deleted",
            or_(User.last_activity_at >= thirty_days_ago, User.last_login_at >= thirty_days_ago)
        ).scalar() or 0

        return AdminUserStatsResponse(
            total_users=total_users,
            verified_users=verified_users,
            unverified_users=unverified_users,
            active_sessions=active_sessions,
            commuter_users=commuter_users,
            demo_users=demo_users,
            dau=dau,
            mau=mau,
            new_today=new_today,
            suspended_accounts=suspended_accounts,
        )

    @staticmethod
    def list_users(
        db: Session,
        search: Optional[str] = None,
        app_type: Optional[str] = None,
        account_status: Optional[str] = None,
        is_verified: Optional[bool] = None,
        skip: int = 0,
        limit: int = 50
    ) -> Tuple[List[User], int]:
        """
        Lists users with search by name/email, filtering by app, status and verification.
        """
        query = db.query(User).filter(User.account_status != "deleted")

        if search:
            s = f"%{search.strip().lower()}%"
            query = query.filter(or_(
                func.lower(User.full_name).like(s),
                func.lower(User.email).like(s)
            ))

        if app_type:
            query = query.filter(User.primary_app == app_type.strip().lower())

        if account_status:
            query = query.filter(User.account_status == account_status.strip().lower())

        if is_verified is not None:
            query = query.filter(User.is_verified == is_verified)

        total_count = query.count()
        users = query.order_by(User.created_at.desc()).offset(skip).limit(limit).all()
        return users, total_count

    @staticmethod
    def get_user_detail(db: Session, user_id: int) -> AdminUserDetailResponse:
        """
        Retrieves detailed user record including recent sessions and login activity.
        """
        user = db.query(User).filter(User.id == user_id).first()
        if not user or user.account_status == "deleted":
            raise HTTPException(
                status_code=status.HTTP_404_NOT_FOUND,
                detail="User not found."
            )

        sessions = db.query(UserSession).filter(
            UserSession.user_id == user.id
        ).order_by(UserSession.last_activity_at.desc()).limit(10).all()

        activities = db.query(LoginActivity).filter(
            LoginActivity.user_id == user.id
        ).order_by(LoginActivity.created_at.desc()).limit(20).all()

        return AdminUserDetailResponse(
            user=UserResponse.model_validate(user),
            sessions=[SessionResponse.model_validate(s) for s in sessions],
            recent_activities=[LoginActivityResponse.model_validate(a) for a in activities],
        )

    @staticmethod
    def suspend_user(
        db: Session,
        admin_user: User,
        user_id: int,
        reason: Optional[str] = None,
        ip_address: Optional[str] = None
    ) -> bool:
        """
        Suspends account and immediately revokes all active sessions.
        """
        user = db.query(User).filter(User.id == user_id).first()
        if not user or user.account_status == "deleted":
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

        if user.role == "admin":
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Cannot suspend administrator accounts through standard user management."
            )

        user.account_status = "suspended"

        # Server-side force logout: revoke all sessions
        sessions = db.query(UserSession).filter(
            UserSession.user_id == user.id,
            UserSession.is_revoked == False
        ).all()
        for s in sessions:
            s.is_revoked = True

        # Log admin audit
        audit = AdminAuditLog(
            admin_id=admin_user.id,
            admin_email=admin_user.email,
            action="SUSPEND_USER",
            target_resource=f"user:{user.id}",
            details_json=json.dumps({"reason": reason or "Administrative suspension", "sessions_revoked": len(sessions)}),
            ip_address=ip_address,
        )
        db.add(audit)
        db.commit()
        return True

    @staticmethod
    def reactivate_user(
        db: Session,
        admin_user: User,
        user_id: int,
        ip_address: Optional[str] = None
    ) -> bool:
        """
        Reactivates a previously suspended account.
        """
        user = db.query(User).filter(User.id == user_id).first()
        if not user or user.account_status == "deleted":
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

        user.account_status = "active"

        audit = AdminAuditLog(
            admin_id=admin_user.id,
            admin_email=admin_user.email,
            action="REACTIVATE_USER",
            target_resource=f"user:{user.id}",
            details_json=json.dumps({"status": "reactivated"}),
            ip_address=ip_address,
        )
        db.add(audit)
        db.commit()
        return True

    @staticmethod
    def revoke_user_sessions(
        db: Session,
        admin_user: User,
        user_id: int,
        ip_address: Optional[str] = None
    ) -> int:
        """
        Forces immediate logout for user by revoking all server-side sessions.
        """
        user = db.query(User).filter(User.id == user_id).first()
        if not user:
            raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="User not found.")

        sessions = db.query(UserSession).filter(
            UserSession.user_id == user.id,
            UserSession.is_revoked == False
        ).all()

        count = len(sessions)
        for s in sessions:
            s.is_revoked = True

        audit = AdminAuditLog(
            admin_id=admin_user.id,
            admin_email=admin_user.email,
            action="FORCE_LOGOUT_REVOKE_SESSIONS",
            target_resource=f"user:{user.id}",
            details_json=json.dumps({"revoked_session_count": count}),
            ip_address=ip_address,
        )
        db.add(audit)
        db.commit()
        return count

    @staticmethod
    def get_audit_logs(db: Session, skip: int = 0, limit: int = 50) -> List[AdminAuditLog]:
        return db.query(AdminAuditLog).order_by(AdminAuditLog.created_at.desc()).offset(skip).limit(limit).all()

    @staticmethod
    def get_login_activities(db: Session, skip: int = 0, limit: int = 50) -> List[LoginActivity]:
        return db.query(LoginActivity).order_by(LoginActivity.created_at.desc()).offset(skip).limit(limit).all()

    @staticmethod
    def export_users_csv(
        db: Session,
        admin_user: User,
        ip_address: Optional[str] = None
    ) -> str:
        """
        Generates a sanitized CSV export containing user metadata.
        Never exposes passwords, hashes, tokens, or security keys.
        """
        users = db.query(User).filter(User.account_status != "deleted").order_by(User.id.asc()).all()

        output = io.StringIO()
        writer = csv.writer(output)
        writer.writerow([
            "User ID",
            "Full Name",
            "Email Address",
            "Role",
            "Account Status",
            "Verified",
            "Primary App",
            "Registration Date",
            "Last Login"
        ])

        for u in users:
            writer.writerow([
                u.id,
                u.full_name,
                u.email,
                u.role,
                u.account_status,
                "YES" if u.is_verified else "NO",
                u.primary_app,
                u.created_at.isoformat() if u.created_at else "",
                u.last_login_at.isoformat() if u.last_login_at else "Never"
            ])

        # Record export in audit log
        audit = AdminAuditLog(
            admin_id=admin_user.id,
            admin_email=admin_user.email,
            action="EXPORT_USERS_CSV",
            target_resource="users_table",
            details_json=json.dumps({"exported_records_count": len(users)}),
            ip_address=ip_address,
        )
        db.add(audit)
        db.commit()

        return output.getvalue()
