"""
Route Riot - Administrator User Management Endpoints
Provides authorized administrator endpoints for live user telemetry, search,
filtering, session revocation, account suspension, audit logs, and sanitized CSV exports.
Strictly protected by server-side RBAC (require_admin).
"""

from typing import Optional, List
from fastapi import APIRouter, Depends, Query, Request, Response, status
from fastapi.responses import PlainTextResponse
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.core.security import require_admin
from backend.app.models.auth import User
from backend.app.schemas.auth import (
    AdminUserStatsResponse,
    UserResponse,
    AdminUserDetailResponse,
    AdminAuditLogResponse,
    LoginActivityResponse,
    GenericMessageResponse,
)
from backend.app.services.user_management_service import UserManagementService

router = APIRouter(prefix="/admin/users", tags=["Administrator User Management"])


def _get_client_ip(request: Request) -> Optional[str]:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else None


@router.get(
    "/stats",
    response_model=AdminUserStatsResponse,
    summary="Retrieve real-time database-derived user telemetry and active session stats"
)
async def get_stats(
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    return UserManagementService.get_user_stats(db)


@router.get(
    "",
    response_model=List[UserResponse],
    summary="List registered users with search, application filter, and pagination"
)
async def list_users(
    search: Optional[str] = Query(None, description="Search by full name or email"),
    app_type: Optional[str] = Query(None, description="Filter by app (commuter, admin, demo)"),
    status: Optional[str] = Query(None, description="Filter by account status (active, unverified, suspended)"),
    is_verified: Optional[bool] = Query(None, description="Filter by verification state"),
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    users, _ = UserManagementService.list_users(
        db, search=search, app_type=app_type, account_status=status, is_verified=is_verified, skip=skip, limit=limit
    )
    return [UserResponse.model_validate(u) for u in users]


@router.get(
    "/audit-logs",
    response_model=List[AdminAuditLogResponse],
    summary="View immutable administrator audit trail"
)
async def get_audit_logs(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    logs = UserManagementService.get_audit_logs(db, skip=skip, limit=limit)
    return [AdminAuditLogResponse.model_validate(l) for l in logs]


@router.get(
    "/login-activity",
    response_model=List[LoginActivityResponse],
    summary="View recent user authentication activities"
)
async def get_login_activity(
    skip: int = Query(0, ge=0),
    limit: int = Query(50, ge=1, le=200),
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    activities = UserManagementService.get_login_activities(db, skip=skip, limit=limit)
    return [LoginActivityResponse.model_validate(a) for a in activities]


@router.get(
    "/export/csv",
    summary="Export sanitized user records to CSV (restricted to administrators)"
)
async def export_csv(
    request: Request,
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    csv_data = UserManagementService.export_users_csv(db, admin_user, ip_addr)
    
    return Response(
        content=csv_data,
        media_type="text/csv",
        headers={
            "Content-Disposition": "attachment; filename=route_riot_users_export.csv"
        }
    )


@router.get(
    "/{user_id}",
    response_model=AdminUserDetailResponse,
    summary="Retrieve detailed user profile, active sessions, and recent logins"
)
async def get_user_detail(
    user_id: int,
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    return UserManagementService.get_user_detail(db, user_id)


@router.post(
    "/{user_id}/suspend",
    response_model=GenericMessageResponse,
    summary="Suspend account and immediately force-revoke all active sessions"
)
async def suspend_user(
    user_id: int,
    request: Request,
    reason: Optional[str] = Query(None, description="Reason for suspension"),
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    UserManagementService.suspend_user(db, admin_user, user_id, reason, ip_addr)
    return GenericMessageResponse(
        success=True,
        message=f"User #{user_id} has been suspended and all active sessions revoked."
    )


@router.post(
    "/{user_id}/reactivate",
    response_model=GenericMessageResponse,
    summary="Reactivate a suspended user account"
)
async def reactivate_user(
    user_id: int,
    request: Request,
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    UserManagementService.reactivate_user(db, admin_user, user_id, ip_addr)
    return GenericMessageResponse(
        success=True,
        message=f"User #{user_id} has been reactivated successfully."
    )


@router.post(
    "/{user_id}/revoke-sessions",
    response_model=GenericMessageResponse,
    summary="Force logout user by revoking all active sessions"
)
async def revoke_sessions(
    user_id: int,
    request: Request,
    admin_user: User = Depends(require_admin),
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    revoked_count = UserManagementService.revoke_user_sessions(db, admin_user, user_id, ip_addr)
    return GenericMessageResponse(
        success=True,
        message=f"Forced logout completed. {revoked_count} active session(s) revoked for User #{user_id}."
    )
