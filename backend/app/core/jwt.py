"""
Route Riot - JWT & Cryptographic Token Module
Generates and verifies short-lived JWT access tokens and hashed refresh tokens.
"""

import hashlib
import secrets
from datetime import datetime, timedelta, timezone
from typing import Optional, Dict, Any, Tuple
import jwt
from backend.app.core.config import settings


def create_access_token(
    user_id: int,
    email: str,
    role: str,
    session_id: str,
    expires_delta: Optional[timedelta] = None
) -> str:
    """Creates a signed, short-lived JWT access token."""
    now = datetime.now(timezone.utc)
    if expires_delta:
        expire = now + expires_delta
    else:
        expire = now + timedelta(minutes=settings.ACCESS_TOKEN_EXPIRE_MINUTES)

    payload: Dict[str, Any] = {
        "sub": str(user_id),
        "email": email.lower().strip(),
        "role": role,
        "session_id": session_id,
        "type": "access",
        "iat": int(now.timestamp()),
        "exp": int(expire.timestamp()),
    }

    return jwt.encode(payload, settings.JWT_SECRET_KEY, algorithm=settings.JWT_ALGORITHM)


def decode_access_token(token: str) -> Optional[Dict[str, Any]]:
    """Decodes and validates a JWT access token."""
    try:
        payload = jwt.decode(
            token,
            settings.JWT_SECRET_KEY,
            algorithms=[settings.JWT_ALGORITHM]
        )
        if payload.get("type") != "access":
            return None
        return payload
    except (jwt.PyJWTError, Exception):
        return None


def create_refresh_token() -> Tuple[str, str]:
    """
    Generates a cryptographically secure random refresh token.
    Returns (raw_token, sha256_hash). The hash is persisted; the raw token is returned to client.
    """
    raw_token = secrets.token_urlsafe(48)
    token_hash = hash_token(raw_token)
    return raw_token, token_hash


def hash_token(raw_token: str) -> str:
    """Hashes a token string using SHA-256 for secure database indexing."""
    return hashlib.sha256(raw_token.encode("utf-8")).hexdigest()


def generate_otp() -> str:
    """Generates a secure 6-digit numeric OTP for mobile entry."""
    # 100000 to 999999 inclusive
    return f"{secrets.randbelow(900000) + 100000:06d}"


def create_secure_token() -> Tuple[str, str]:
    """Generates a secure URL token. Returns (raw_token, sha256_hash)."""
    raw_token = secrets.token_urlsafe(32)
    token_hash = hash_token(raw_token)
    return raw_token, token_hash
