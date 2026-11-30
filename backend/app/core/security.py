"""
Route Riot - Security and Authentication Module
Provides API Key verification for edge ingestion and token verification helpers,
along with production-oriented JWT Bearer token authentication and Role-Based Access Control (RBAC).
"""

from typing import Optional
from datetime import datetime, timezone
from fastapi import Security, HTTPException, status, Depends
from fastapi.security import HTTPBearer, HTTPAuthorizationCredentials
from fastapi.security.api_key import APIKeyHeader
from sqlalchemy.orm import Session

from backend.app.core.config import settings
from backend.app.core.jwt import decode_access_token
from backend.app.database.session import get_db
from backend.app.models.auth import User, UserSession

API_KEY_HEADER = APIKeyHeader(name="X-API-KEY", auto_error=False)
ADMIN_KEY_HEADER = APIKeyHeader(name="X-ADMIN-KEY", auto_error=False)
http_bearer = HTTPBearer(auto_error=False)


async def verify_sensor_api_key(
    api_key: Optional[str] = Security(API_KEY_HEADER)
) -> str:
    """
    Validates edge IoT sensor and Computer Vision ingest requests via API key.
    Completely isolated from human user credentials.
    """
    if not api_key or api_key != settings.SENSOR_INGEST_API_KEY:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: Invalid or missing X-API-KEY authentication header"
        )
    return api_key


async def verify_admin_key(
    admin_key: Optional[str] = Security(ADMIN_KEY_HEADER)
) -> str:
    """
    [DEPRECATED] Legacy administrative access key check.
    All human administrator operations REQUIRE valid JWT Bearer tokens with require_admin RBAC.
    All hardcoded fallback credentials have been permanently removed.
    Validates strictly against settings.ADMIN_API_KEY if configured.
    """
    if not admin_key or not settings.ADMIN_API_KEY or admin_key != settings.ADMIN_API_KEY:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Forbidden: Administrative authorization required (missing or invalid X-ADMIN-KEY)"
        )
    return admin_key


async def get_current_user(
    auth: Optional[HTTPAuthorizationCredentials] = Security(http_bearer),
    db: Session = Depends(get_db)
) -> User:
    """
    Validates JWT access token, checks user existence, session revocation and active status.
    """
    if not auth or not auth.credentials:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Authentication required. Please log in.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    payload = decode_access_token(auth.credentials)
    if not payload:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired access token.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user_id_str = payload.get("sub")
    session_id = payload.get("session_id")
    if not user_id_str or not session_id:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Malformed token claims.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    try:
        user_id = int(user_id_str)
    except ValueError:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid subject claim.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    user = db.query(User).filter(User.id == user_id).first()
    if not user or user.account_status == "deleted":
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Account does not exist or has been deleted.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Verify session is not revoked or expired
    session_obj = db.query(UserSession).filter(
        UserSession.session_id == session_id,
        UserSession.user_id == user.id,
        UserSession.is_revoked == False
    ).first()

    if not session_obj:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session has been revoked or expired. Please log in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Check session expiration
    now = datetime.now(timezone.utc)
    # Ensure session_obj.expires_at is timezone-aware for comparison
    sess_exp = session_obj.expires_at
    if sess_exp.tzinfo is None:
        sess_exp = sess_exp.replace(tzinfo=timezone.utc)
    if sess_exp < now:
        session_obj.is_revoked = True
        db.commit()
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Session has expired. Please log in again.",
            headers={"WWW-Authenticate": "Bearer"},
        )

    # Update last activity
    session_obj.last_activity_at = now
    user.last_activity_at = now
    db.commit()

    return user


async def get_current_active_user(
    current_user: User = Depends(get_current_user)
) -> User:
    """
    Enforces that user is active and email is verified.
    """
    if current_user.account_status == "suspended":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Account is suspended. Please contact BMTC transit administration."
        )

    if not current_user.is_verified:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Email address has not been verified. Please verify your email."
        )

    return current_user


async def require_admin(
    current_user: User = Depends(get_current_active_user)
) -> User:
    """
    Enforces Role-Based Access Control (RBAC): user must possess 'admin' role.
    """
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Access denied: Administrator privileges required."
        )
    return current_user
