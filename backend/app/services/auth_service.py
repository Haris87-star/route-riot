"""
Route Riot - Authentication & Session Business Logic Service
Handles registration, email verification, brute-force throttling,
Argon2id authentication, 3-factor admin access, token rotation, and password resets.
"""

import uuid
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional, Tuple, Dict, Any
from fastapi import HTTPException, status
from sqlalchemy.orm import Session

from backend.app.core.config import settings
from backend.app.core.password import hash_password, verify_password, validate_password_strength
from backend.app.core.jwt import (
    create_access_token,
    create_refresh_token,
    create_secure_token,
    generate_otp,
    hash_token,
)
from backend.app.models.auth import (
    User,
    UserSession,
    EmailVerificationToken,
    PasswordResetToken,
    LoginActivity,
    AdminAuditLog,
)
from backend.app.schemas.auth import (
    UserRegisterRequest,
    UserLoginRequest,
    AdminLoginRequest,
    AuthResponse,
    UserResponse,
)
from backend.app.services.email_service import EmailService


class AuthService:

    @staticmethod
    def register_user(
        db: Session,
        req: UserRegisterRequest,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None
    ) -> Tuple[User, Dict[str, Any]]:
        """
        Registers a new user account with normalized email, strong password validation,
        and dispatches single-use expiring email verification.
        """
        # 1. Enforce password complexity
        is_strong, err_msg = validate_password_strength(req.password)
        if not is_strong:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=err_msg
            )

        # 2. Check for duplicate normalized email
        norm_email = req.email.lower().strip()
        existing = db.query(User).filter(User.email == norm_email).first()
        if existing:
            if existing.account_status != "deleted":
                # Reject duplicate registration
                raise HTTPException(
                    status_code=status.HTTP_409_CONFLICT,
                    detail="An account with this email address already exists."
                )

        # 3. Create unverified user
        hashed_pwd = hash_password(req.password)
        new_user = User(
            full_name=req.full_name.strip(),
            email=norm_email,
            hashed_password=hashed_pwd,
            role="commuter",  # Public registration is strictly commuter
            account_status="unverified",
            is_verified=False,
            primary_app=req.app_type,
            failed_login_attempts=0,
        )
        db.add(new_user)
        db.commit()
        db.refresh(new_user)

        # 4. Generate verification token & 6-digit OTP
        raw_token, token_hash = create_secure_token()
        otp = generate_otp()
        now = datetime.now(timezone.utc)
        expires_at = now + timedelta(hours=settings.EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS)

        verif_token = EmailVerificationToken(
            user_id=new_user.id,
            token_hash=token_hash,
            otp_code=otp,
            expires_at=expires_at,
        )
        db.add(verif_token)
        db.commit()

        # 5. Dispatch verification email (or dev log)
        delivery_info = EmailService.send_verification_email(
            recipient_email=new_user.email,
            full_name=new_user.full_name,
            otp_code=otp,
            token=raw_token
        )

        return new_user, delivery_info

    @staticmethod
    def verify_email(
        db: Session,
        email: str,
        otp_code: Optional[str] = None,
        token: Optional[str] = None
    ) -> bool:
        """
        Validates single-use verification token or OTP, transitions user to active.
        """
        norm_email = email.lower().strip()
        user = db.query(User).filter(User.email == norm_email).first()
        if not user:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid verification request."
            )

        if user.is_verified and user.account_status == "active":
            return True  # Already verified

        now = datetime.now(timezone.utc)
        query = db.query(EmailVerificationToken).filter(
            EmailVerificationToken.user_id == user.id,
            EmailVerificationToken.used_at.is_(None),
            EmailVerificationToken.expires_at > now
        )

        if otp_code:
            token_record = query.filter(EmailVerificationToken.otp_code == otp_code.strip()).first()
        elif token:
            token_h = hash_token(token.strip())
            token_record = query.filter(EmailVerificationToken.token_hash == token_h).first()
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Verification code or token is required."
            )

        if not token_record:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid or expired verification code."
            )

        # Mark token used & user active
        token_record.used_at = now
        user.is_verified = True
        if user.account_status == "unverified":
            user.account_status = "active"
        db.commit()
        return True

    @staticmethod
    def resend_verification(db: Session, email: str) -> Dict[str, Any]:
        """
        Resends email verification code with rate limiting (max 3 resends in last hour).
        """
        norm_email = email.lower().strip()
        user = db.query(User).filter(User.email == norm_email).first()
        if not user:
            # Generic response to prevent account enumeration
            return {
                "success": True,
                "message": "If an unverified account exists for this email, a verification code has been dispatched."
            }

        if user.is_verified:
            return {
                "success": True,
                "message": "This email address is already verified."
            }

        now = datetime.now(timezone.utc)
        one_hour_ago = now - timedelta(hours=1)
        recent_count = db.query(EmailVerificationToken).filter(
            EmailVerificationToken.user_id == user.id,
            EmailVerificationToken.created_at >= one_hour_ago
        ).count()

        if recent_count >= 3:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Too many verification requests. Please wait an hour before requesting again."
            )

        # Invalidate old unused tokens
        old_tokens = db.query(EmailVerificationToken).filter(
            EmailVerificationToken.user_id == user.id,
            EmailVerificationToken.used_at.is_(None)
        ).all()
        for t in old_tokens:
            t.used_at = now

        # Generate new token
        raw_token, token_hash = create_secure_token()
        otp = generate_otp()
        expires_at = now + timedelta(hours=settings.EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS)

        verif_token = EmailVerificationToken(
            user_id=user.id,
            token_hash=token_hash,
            otp_code=otp,
            expires_at=expires_at,
        )
        db.add(verif_token)
        db.commit()

        delivery_info = EmailService.send_verification_email(
            recipient_email=user.email,
            full_name=user.full_name,
            otp_code=otp,
            token=raw_token
        )
        return delivery_info

    @staticmethod
    def login_user(
        db: Session,
        req: UserLoginRequest,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None
    ) -> AuthResponse:
        """
        Standard commuter/demo login using Argon2id, lockout check, and session generation.
        """
        norm_email = req.email.lower().strip()
        now = datetime.now(timezone.utc)

        user = db.query(User).filter(User.email == norm_email).first()

        # Brute force check
        if user and user.lockout_until:
            lockout_time = user.lockout_until
            if lockout_time.tzinfo is None:
                lockout_time = lockout_time.replace(tzinfo=timezone.utc)
            if lockout_time > now:
                remaining = int((lockout_time - now).total_seconds() / 60) + 1
                AuthService._log_activity(db, user.id, norm_email, req.app_type, "FAILED_RATE_LIMITED", ip_address, user_agent)
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Account temporarily locked due to multiple failed login attempts. Try again in {remaining} minutes."
                )
            else:
                user.lockout_until = None
                user.failed_login_attempts = 0
                db.commit()

        # Validate credentials
        if not user or not verify_password(req.password, user.hashed_password):
            if user:
                user.failed_login_attempts += 1
                if user.failed_login_attempts >= settings.AUTH_RATE_LIMIT_MAX_ATTEMPTS:
                    user.lockout_until = now + timedelta(minutes=settings.AUTH_RATE_LIMIT_LOCKOUT_MINUTES)
                db.commit()
                AuthService._log_activity(db, user.id, norm_email, req.app_type, "FAILED_INVALID_PASSWORD", ip_address, user_agent)
            else:
                AuthService._log_activity(db, None, norm_email, req.app_type, "FAILED_INVALID_USER", ip_address, user_agent)

            # Generic error to prevent account enumeration
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid email or password."
            )

        # Check account status
        if user.account_status == "suspended":
            AuthService._log_activity(db, user.id, norm_email, req.app_type, "FAILED_SUSPENDED", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Account is suspended. Please contact transit administration."
            )

        if not user.is_verified:
            AuthService._log_activity(db, user.id, norm_email, req.app_type, "FAILED_UNVERIFIED", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Email address not verified. Please verify your email before logging in."
            )

        # Success - reset failed counters
        user.failed_login_attempts = 0
        user.lockout_until = None
        user.last_login_at = now
        user.last_activity_at = now

        # Create session with rotating refresh token
        session_id = str(uuid.uuid4())
        raw_refresh, refresh_hash = create_refresh_token()
        sess_expires = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)

        session_obj = UserSession(
            session_id=session_id,
            user_id=user.id,
            refresh_token_hash=refresh_hash,
            app_type=req.app_type,
            device_info=req.device_info,
            ip_address=ip_address,
            user_agent=user_agent,
            expires_at=sess_expires,
        )
        db.add(session_obj)

        AuthService._log_activity(db, user.id, norm_email, req.app_type, "SUCCESS", ip_address, user_agent)
        db.commit()

        # Generate JWT access token
        access_token = create_access_token(
            user_id=user.id,
            email=user.email,
            role=user.role,
            session_id=session_id,
        )

        return AuthResponse(
            access_token=access_token,
            refresh_token=raw_refresh,
            token_type="Bearer",
            expires_in_seconds=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
            user=UserResponse.model_validate(user),
        )

    @staticmethod
    def admin_login(
        db: Session,
        req: AdminLoginRequest,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None
    ) -> AuthResponse:
        """
        Three-factor Administrator Authentication:
        1. Registered administrator email
        2. Correct administrator password
        3. Secret server-validated administrator access key
        Must also possess 'admin' role.
        """
        norm_email = req.email.lower().strip()
        now = datetime.now(timezone.utc)
        user = db.query(User).filter(User.email == norm_email).first()

        # Brute force check
        if user and user.lockout_until:
            lockout_time = user.lockout_until
            if lockout_time.tzinfo is None:
                lockout_time = lockout_time.replace(tzinfo=timezone.utc)
            if lockout_time > now:
                remaining = int((lockout_time - now).total_seconds() / 60) + 1
                AuthService._log_activity(db, user.id, norm_email, "admin", "FAILED_RATE_LIMITED", ip_address, user_agent)
                raise HTTPException(
                    status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                    detail=f"Administrator portal locked. Try again in {remaining} minutes."
                )

        # 1. Verify User & Role
        if not user or user.role != "admin":
            AuthService._log_activity(db, user.id if user else None, norm_email, "admin", "FAILED_NON_ADMIN", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid administrative credentials or authorization key."
            )

        # 2. Verify Password
        if not verify_password(req.password, user.hashed_password):
            user.failed_login_attempts += 1
            if user.failed_login_attempts >= settings.AUTH_RATE_LIMIT_MAX_ATTEMPTS:
                user.lockout_until = now + timedelta(minutes=settings.AUTH_RATE_LIMIT_LOCKOUT_MINUTES)
            db.commit()
            AuthService._log_activity(db, user.id, norm_email, "admin", "FAILED_INVALID_PASSWORD", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid administrative credentials or authorization key."
            )

        # 3. Verify Secret Admin Access Key (constant time comparison)
        key_valid = False
        if settings.ADMIN_ACCESS_KEY_HASH:
            key_valid = verify_password(req.admin_access_key, settings.ADMIN_ACCESS_KEY_HASH)
        else:
            key_valid = secrets.compare_digest(req.admin_access_key, settings.ADMIN_ACCESS_KEY)

        if not key_valid:
            user.failed_login_attempts += 1
            if user.failed_login_attempts >= settings.AUTH_RATE_LIMIT_MAX_ATTEMPTS:
                user.lockout_until = now + timedelta(minutes=settings.AUTH_RATE_LIMIT_LOCKOUT_MINUTES)
            db.commit()
            AuthService._log_activity(db, user.id, norm_email, "admin", "FAILED_ADMIN_KEY", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid administrative credentials or authorization key."
            )

        # Check account status
        if user.account_status == "suspended":
            AuthService._log_activity(db, user.id, norm_email, "admin", "FAILED_SUSPENDED", ip_address, user_agent)
            raise HTTPException(
                status_code=status.HTTP_403_FORBIDDEN,
                detail="Administrator account is suspended."
            )

        # Success - reset counters
        user.failed_login_attempts = 0
        user.lockout_until = None
        user.last_login_at = now
        user.last_activity_at = now

        session_id = str(uuid.uuid4())
        raw_refresh, refresh_hash = create_refresh_token()
        sess_expires = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)

        session_obj = UserSession(
            session_id=session_id,
            user_id=user.id,
            refresh_token_hash=refresh_hash,
            app_type="admin",
            device_info=req.device_info,
            ip_address=ip_address,
            user_agent=user_agent,
            expires_at=sess_expires,
        )
        db.add(session_obj)

        AuthService._log_activity(db, user.id, norm_email, "admin", "SUCCESS", ip_address, user_agent)
        
        # Log administrator session start to audit log
        audit = AdminAuditLog(
            admin_id=user.id,
            admin_email=user.email,
            action="ADMIN_LOGIN_SUCCESS",
            target_resource=f"session:{session_id}",
            details_json=f'{{"device_info": "{req.device_info or ""}"}}',
            ip_address=ip_address,
        )
        db.add(audit)
        db.commit()

        access_token = create_access_token(
            user_id=user.id,
            email=user.email,
            role="admin",
            session_id=session_id,
        )

        return AuthResponse(
            access_token=access_token,
            refresh_token=raw_refresh,
            token_type="Bearer",
            expires_in_seconds=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
            user=UserResponse.model_validate(user),
        )

    @staticmethod
    def refresh_tokens(
        db: Session,
        raw_refresh_token: str,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None
    ) -> AuthResponse:
        """
        Validates refresh token, rotates it to a new one, and returns fresh access token.
        """
        token_h = hash_token(raw_refresh_token.strip())
        now = datetime.now(timezone.utc)

        session_obj = db.query(UserSession).filter(
            UserSession.refresh_token_hash == token_h,
            UserSession.is_revoked == False
        ).first()

        if not session_obj:
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Invalid or revoked refresh token."
            )

        sess_exp = session_obj.expires_at
        if sess_exp.tzinfo is None:
            sess_exp = sess_exp.replace(tzinfo=timezone.utc)
        if sess_exp < now:
            session_obj.is_revoked = True
            db.commit()
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Refresh token expired. Please log in again."
            )

        user = db.query(User).filter(User.id == session_obj.user_id).first()
        if not user or user.account_status != "active":
            session_obj.is_revoked = True
            db.commit()
            raise HTTPException(
                status_code=status.HTTP_401_UNAUTHORIZED,
                detail="Account is inactive or suspended."
            )

        # Token Rotation: Issue new refresh token and update hash
        new_raw_refresh, new_refresh_hash = create_refresh_token()
        session_obj.refresh_token_hash = new_refresh_hash
        session_obj.last_activity_at = now
        session_obj.expires_at = now + timedelta(days=settings.REFRESH_TOKEN_EXPIRE_DAYS)
        user.last_activity_at = now
        db.commit()

        new_access_token = create_access_token(
            user_id=user.id,
            email=user.email,
            role=user.role,
            session_id=session_obj.session_id,
        )

        return AuthResponse(
            access_token=new_access_token,
            refresh_token=new_raw_refresh,
            token_type="Bearer",
            expires_in_seconds=settings.ACCESS_TOKEN_EXPIRE_MINUTES * 60,
            user=UserResponse.model_validate(user),
        )

    @staticmethod
    def logout(db: Session, user: User, session_id: Optional[str] = None) -> bool:
        """
        Revokes user session on server-side.
        """
        if session_id:
            sess = db.query(UserSession).filter(
                UserSession.session_id == session_id,
                UserSession.user_id == user.id
            ).first()
            if sess:
                sess.is_revoked = True
                db.commit()
        return True

    @staticmethod
    def forgot_password(db: Session, email: str) -> Dict[str, Any]:
        """
        Dispatches password reset link & 6-digit OTP code if account exists.
        Always returns generic confirmation to prevent user enumeration.
        """
        norm_email = email.lower().strip()
        user = db.query(User).filter(User.email == norm_email).first()

        generic_response = {
            "success": True,
            "message": "If an account exists with this email address, password reset instructions have been dispatched."
        }

        if not user or user.account_status == "deleted":
            return generic_response

        now = datetime.now(timezone.utc)
        raw_token, token_hash = create_secure_token()
        otp = generate_otp()
        expires_at = now + timedelta(hours=settings.PASSWORD_RESET_TOKEN_EXPIRE_HOURS)

        reset_record = PasswordResetToken(
            user_id=user.id,
            token_hash=token_hash,
            otp_code=otp,
            expires_at=expires_at,
        )
        db.add(reset_record)
        db.commit()

        EmailService.send_password_reset_email(
            recipient_email=user.email,
            full_name=user.full_name,
            otp_code=otp,
            token=raw_token
        )

        return generic_response

    @staticmethod
    def reset_password(
        db: Session,
        email: str,
        new_password: str,
        otp_code: Optional[str] = None,
        token: Optional[str] = None
    ) -> bool:
        """
        Verifies single-use reset token or OTP, updates Argon2id password hash,
        and revokes all active sessions for security.
        """
        is_strong, err_msg = validate_password_strength(new_password)
        if not is_strong:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail=err_msg
            )

        norm_email = email.lower().strip()
        user = db.query(User).filter(User.email == norm_email).first()
        if not user:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid password reset request."
            )

        now = datetime.now(timezone.utc)
        query = db.query(PasswordResetToken).filter(
            PasswordResetToken.user_id == user.id,
            PasswordResetToken.used_at.is_(None),
            PasswordResetToken.expires_at > now
        )

        if otp_code:
            reset_record = query.filter(PasswordResetToken.otp_code == otp_code.strip()).first()
        elif token:
            token_h = hash_token(token.strip())
            reset_record = query.filter(PasswordResetToken.token_hash == token_h).first()
        else:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Reset code or token is required."
            )

        if not reset_record:
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Invalid or expired password reset code."
            )

        # Mark token used
        reset_record.used_at = now

        # Update password hash
        user.hashed_password = hash_password(new_password)
        user.failed_login_attempts = 0
        user.lockout_until = None

        # Revoke all active sessions upon password reset (enterprise security invariant)
        active_sessions = db.query(UserSession).filter(
            UserSession.user_id == user.id,
            UserSession.is_revoked == False
        ).all()
        for s in active_sessions:
            s.is_revoked = True

        db.commit()
        return True

    @staticmethod
    def delete_account(db: Session, user: User, password_confirm: str) -> bool:
        """
        Soft-deletes user account, revokes all sessions, and clears credentials.
        """
        if not verify_password(password_confirm, user.hashed_password):
            raise HTTPException(
                status_code=status.HTTP_400_BAD_REQUEST,
                detail="Incorrect password confirmation."
            )

        user.account_status = "deleted"
        user.is_verified = False
        user.email = f"deleted_{user.id}_{secrets.token_hex(4)}@deleted.local"

        # Revoke all sessions
        sessions = db.query(UserSession).filter(UserSession.user_id == user.id).all()
        for s in sessions:
            s.is_revoked = True

        db.commit()
        return True

    @staticmethod
    def _log_activity(
        db: Session,
        user_id: Optional[int],
        email: str,
        app_type: str,
        status_str: str,
        ip_address: Optional[str] = None,
        user_agent: Optional[str] = None
    ) -> None:
        try:
            log = LoginActivity(
                user_id=user_id,
                email=email,
                app_type=app_type,
                status=status_str,
                ip_address=ip_address,
                user_agent=user_agent,
            )
            db.add(log)
            db.commit()
        except Exception:
            db.rollback()
