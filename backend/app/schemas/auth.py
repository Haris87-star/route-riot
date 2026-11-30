"""
Route Riot - Pydantic Schemas for Authentication and User Management
Provides strict input validation, normalization, and sanitized response models.
"""

from datetime import datetime
import re
from typing import Optional, List, Dict, Any
from pydantic import BaseModel, Field, field_validator, ConfigDict


def _clean_email(v: str) -> str:
    v = v.lower().strip()
    if not re.match(r"^[^@\s]+@[^@\s]+\.[^@\s]+$", v):
        raise ValueError("Invalid email address format.")
    return v


# ============================================================================
# AUTHENTICATION REQUEST SCHEMAS
# ============================================================================

class UserRegisterRequest(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=128, description="User full name")
    email: str = Field(..., description="User email address")
    password: str = Field(..., min_length=8, max_length=128, description="User password")
    app_type: str = Field("commuter", description="Application registering from: commuter, admin, or demo")

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)

    @field_validator("app_type")
    @classmethod
    def validate_app_type(cls, v: str) -> str:
        v = v.lower().strip()
        if v not in ("commuter", "admin", "demo"):
            return "commuter"
        return v


class UserVerifyEmailRequest(BaseModel):
    email: str
    otp_code: Optional[str] = Field(None, min_length=6, max_length=6, description="6-digit OTP code")
    token: Optional[str] = Field(None, description="Web verification token")

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)


class ResendVerificationRequest(BaseModel):
    email: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)


class UserLoginRequest(BaseModel):
    email: str
    password: str
    app_type: str = Field("commuter", description="Application logging in from")
    device_info: Optional[str] = Field(None, max_length=255)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)

    @field_validator("app_type")
    @classmethod
    def validate_app_type(cls, v: str) -> str:
        v = v.lower().strip()
        if v not in ("commuter", "admin", "demo"):
            return "commuter"
        return v


class AdminLoginRequest(BaseModel):
    email: str
    password: str
    admin_access_key: str = Field(..., min_length=1, description="Secret server-validated administrator access key")
    device_info: Optional[str] = Field(None, max_length=255)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)


class TokenRefreshRequest(BaseModel):
    refresh_token: str = Field(..., min_length=16, description="Rotating refresh token")


class ForgotPasswordRequest(BaseModel):
    email: str

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)


class ResetPasswordRequest(BaseModel):
    email: str
    otp_code: Optional[str] = Field(None, min_length=6, max_length=6)
    token: Optional[str] = Field(None)
    new_password: str = Field(..., min_length=8, max_length=128)

    @field_validator("email")
    @classmethod
    def normalize_email(cls, v: str) -> str:
        return _clean_email(v)


class UpdateProfileRequest(BaseModel):
    full_name: str = Field(..., min_length=2, max_length=128)


class DeleteAccountRequest(BaseModel):
    password: str = Field(..., min_length=1, description="Password confirmation to delete account")


# ============================================================================
# RESPONSE SCHEMAS
# ============================================================================

class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    full_name: str
    email: str
    role: str
    account_status: str
    is_verified: bool
    primary_app: str
    last_login_at: Optional[datetime] = None
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "Bearer"
    expires_in_seconds: int
    user: UserResponse


class SessionResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    session_id: str
    app_type: str
    device_info: Optional[str]
    ip_address: Optional[str]
    created_at: datetime
    last_activity_at: datetime
    is_revoked: bool


class AdminUserStatsResponse(BaseModel):
    total_users: int
    verified_users: int
    unverified_users: int
    active_sessions: int
    commuter_users: int
    demo_users: int
    dau: int
    mau: int
    new_today: int
    suspended_accounts: int


class LoginActivityResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    user_id: Optional[int]
    email: str
    app_type: str
    status: str
    ip_address: Optional[str]
    user_agent: Optional[str]
    created_at: datetime


class AdminAuditLogResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    admin_id: Optional[int]
    admin_email: str
    action: str
    target_resource: str
    details_json: Optional[str]
    ip_address: Optional[str]
    created_at: datetime


class AdminUserDetailResponse(BaseModel):
    user: UserResponse
    sessions: List[SessionResponse]
    recent_activities: List[LoginActivityResponse]


class GenericMessageResponse(BaseModel):
    success: bool
    message: str
    details: Optional[Dict[str, Any]] = None
