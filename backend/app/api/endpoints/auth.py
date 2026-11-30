"""
Route Riot - Centralized Authentication Endpoints
Provides registration, verification, login, refresh, logout, password recovery,
and profile management for Commuter, Admin, and Demo applications.
"""

from typing import Optional
from fastapi import APIRouter, Depends, Request, status, HTTPException
from sqlalchemy.orm import Session

from backend.app.database.session import get_db
from backend.app.core.security import get_current_user, get_current_active_user
from backend.app.models.auth import User
from backend.app.schemas.auth import (
    UserRegisterRequest,
    UserVerifyEmailRequest,
    ResendVerificationRequest,
    UserLoginRequest,
    AdminLoginRequest,
    TokenRefreshRequest,
    ForgotPasswordRequest,
    ResetPasswordRequest,
    UpdateProfileRequest,
    DeleteAccountRequest,
    AuthResponse,
    UserResponse,
    GenericMessageResponse,
)
from backend.app.services.auth_service import AuthService

router = APIRouter(prefix="/auth", tags=["Centralized Authentication"])


def _get_client_ip(request: Request) -> Optional[str]:
    forwarded = request.headers.get("x-forwarded-for")
    if forwarded:
        return forwarded.split(",")[0].strip()
    return request.client.host if request.client else None


def _get_user_agent(request: Request) -> Optional[str]:
    return request.headers.get("user-agent")


@router.post(
    "/register",
    response_model=GenericMessageResponse,
    status_code=status.HTTP_201_CREATED,
    summary="Register a new user account"
)
async def register(
    req: UserRegisterRequest,
    request: Request,
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    u_agent = _get_user_agent(request)
    user, delivery_info = AuthService.register_user(db, req, ip_addr, u_agent)
    
    return GenericMessageResponse(
        success=True,
        message="Account registered successfully. Please verify your email with the verification code.",
        details={
            "email": user.email,
            "delivery": delivery_info,
        }
    )


@router.post(
    "/verify-email",
    response_model=GenericMessageResponse,
    summary="Verify email ownership using single-use OTP or token"
)
async def verify_email(
    req: UserVerifyEmailRequest,
    db: Session = Depends(get_db)
):
    AuthService.verify_email(db, req.email, req.otp_code, req.token)
    return GenericMessageResponse(
        success=True,
        message="Email successfully verified. You may now log in to your Route Riot application."
    )


@router.post(
    "/resend-verification",
    response_model=GenericMessageResponse,
    summary="Resend verification email (rate limited)"
)
async def resend_verification(
    req: ResendVerificationRequest,
    db: Session = Depends(get_db)
):
    delivery_info = AuthService.resend_verification(db, req.email)
    return GenericMessageResponse(
        success=True,
        message="If an unverified account exists, a verification code has been dispatched.",
        details=delivery_info
    )


@router.post(
    "/login",
    response_model=AuthResponse,
    summary="Authenticate user via email and password (Commuter & Demo apps)"
)
async def login(
    req: UserLoginRequest,
    request: Request,
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    u_agent = _get_user_agent(request)
    return AuthService.login_user(db, req, ip_addr, u_agent)


@router.post(
    "/admin/login",
    response_model=AuthResponse,
    summary="Three-factor administrator authentication"
)
async def admin_login(
    req: AdminLoginRequest,
    request: Request,
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    u_agent = _get_user_agent(request)
    return AuthService.admin_login(db, req, ip_addr, u_agent)


@router.post(
    "/refresh",
    response_model=AuthResponse,
    summary="Rotate refresh token and issue fresh short-lived access token"
)
async def refresh_tokens(
    req: TokenRefreshRequest,
    request: Request,
    db: Session = Depends(get_db)
):
    ip_addr = _get_client_ip(request)
    u_agent = _get_user_agent(request)
    return AuthService.refresh_tokens(db, req.refresh_token, ip_addr, u_agent)


@router.post(
    "/logout",
    response_model=GenericMessageResponse,
    summary="Revoke active user session"
)
async def logout(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db)
):
    # Retrieve current session id if available
    AuthService.logout(db, current_user, None)
    return GenericMessageResponse(
        success=True,
        message="Logged out successfully. Active session revoked."
    )


@router.post(
    "/forgot-password",
    response_model=GenericMessageResponse,
    summary="Initiate password reset (rate limited)"
)
async def forgot_password(
    req: ForgotPasswordRequest,
    db: Session = Depends(get_db)
):
    res = AuthService.forgot_password(db, req.email)
    return GenericMessageResponse(
        success=True,
        message=res["message"]
    )


@router.post(
    "/reset-password",
    response_model=GenericMessageResponse,
    summary="Complete password reset and revoke existing sessions"
)
async def reset_password(
    req: ResetPasswordRequest,
    db: Session = Depends(get_db)
):
    AuthService.reset_password(db, req.email, req.new_password, req.otp_code, req.token)
    return GenericMessageResponse(
        success=True,
        message="Password has been successfully updated. All previous sessions have been revoked. Please log in."
    )


@router.get(
    "/me",
    response_model=UserResponse,
    summary="Retrieve authenticated user profile"
)
async def get_profile(
    current_user: User = Depends(get_current_active_user)
):
    return UserResponse.model_validate(current_user)


@router.put(
    "/me",
    response_model=UserResponse,
    summary="Update authenticated user profile"
)
async def update_profile(
    req: UpdateProfileRequest,
    current_user: User = Depends(get_current_active_user),
    db: Session = Depends(get_db)
):
    current_user.full_name = req.full_name.strip()
    db.commit()
    db.refresh(current_user)
    return UserResponse.model_validate(current_user)


@router.delete(
    "/me",
    response_model=GenericMessageResponse,
    summary="Self-delete user account (soft delete and session revocation)"
)
async def delete_account(
    req: DeleteAccountRequest,
    current_user: User = Depends(get_current_active_user),
    db: Session = Depends(get_db)
):
    AuthService.delete_account(db, current_user, req.password)
    return GenericMessageResponse(
        success=True,
        message="Your Route Riot account has been deleted and all sessions revoked."
    )
