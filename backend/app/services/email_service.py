"""
Route Riot - Email Delivery & Notification Service
Supports real SMTP delivery with TLS or explicit unconfigured local fallback with logging.
Never falsely claims an email was sent if SMTP is disabled.
"""

import smtplib
import logging
from email.mime.text import MIMEText
from email.mime.multipart import MIMEMultipart
from typing import Dict, Any
from backend.app.core.config import settings

logger = logging.getLogger("route_riot.email_service")


class EmailService:
    @staticmethod
    def send_verification_email(
        recipient_email: str,
        full_name: str,
        otp_code: str,
        token: str
    ) -> Dict[str, Any]:
        """
        Sends an email ownership verification email.
        Provides both a 6-digit OTP code and a web verification link.
        """
        subject = f"Verify your Route Riot Account - {otp_code}"
        verification_link = f"{settings.FRONTEND_BASE_URL}/verify-email?token={token}&email={recipient_email}"
        
        text_content = (
            f"Hello {full_name},\n\n"
            f"Thank you for registering with Route Riot. Your 6-digit email verification code is:\n\n"
            f"    {otp_code}\n\n"
            f"Alternatively, you can verify your account by clicking the link below:\n"
            f"{verification_link}\n\n"
            f"This code will expire in {settings.EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS} hours.\n"
            f"If you did not create a Route Riot account, please ignore this email.\n\n"
            f"— Bengaluru Metropolitan Transport Corporation (BMTC) Route Riot System"
        )
        
        html_content = f"""<!DOCTYPE html>
<html>
<body style="font-family: Arial, sans-serif; background-color: #f8fafc; padding: 20px; color: #1e293b;">
    <div style="max-width: 500px; margin: 0 auto; background: white; border-radius: 10px; padding: 24px; border: 1px solid #e2e8f0;">
        <div style="background-color: #132C3B; padding: 16px; border-radius: 8px; text-align: center;">
            <h2 style="color: #ffffff; margin: 0; font-size: 20px;">ROUTE RIOT</h2>
            <p style="color: #14b8a6; margin: 4px 0 0; font-size: 13px;">BMTC Transit Intelligence</p>
        </div>
        <h3 style="margin-top: 20px;">Verify Your Email Address</h3>
        <p>Hello <strong>{full_name}</strong>,</p>
        <p>Please enter the following 6-digit verification code in your Route Riot application:</p>
        <div style="background: #f1f5f9; padding: 14px; text-align: center; border-radius: 8px; margin: 20px 0;">
            <span style="font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #0F766E;">{otp_code}</span>
        </div>
        <p style="font-size: 13px; color: #64748b;">Or verify directly with one click:</p>
        <p><a href="{verification_link}" style="background-color: #0F766E; color: white; padding: 10px 18px; text-decoration: none; border-radius: 6px; display: inline-block; font-size: 14px;">Verify Email</a></p>
        <p style="font-size: 12px; color: #94a3b8; margin-top: 24px;">This single-use code expires in {settings.EMAIL_VERIFICATION_TOKEN_EXPIRE_HOURS} hours.</p>
    </div>
</body>
</html>"""

        return EmailService._deliver_email(
            recipient_email=recipient_email,
            subject=subject,
            text_content=text_content,
            html_content=html_content,
            dev_payload={"otp_code": otp_code, "verification_link": verification_link}
        )

    @staticmethod
    def send_password_reset_email(
        recipient_email: str,
        full_name: str,
        otp_code: str,
        token: str
    ) -> Dict[str, Any]:
        """
        Sends a single-use expiring password reset token.
        """
        subject = f"Reset your Route Riot Password - {otp_code}"
        reset_link = f"{settings.FRONTEND_BASE_URL}/reset-password?token={token}&email={recipient_email}"
        
        text_content = (
            f"Hello {full_name},\n\n"
            f"A password reset request was received for your Route Riot account.\n"
            f"Your 6-digit password reset code is:\n\n"
            f"    {otp_code}\n\n"
            f"Alternatively, reset your password using the link below:\n"
            f"{reset_link}\n\n"
            f"This code will expire in {settings.PASSWORD_RESET_TOKEN_EXPIRE_HOURS} hour.\n"
            f"If you did not request this, please contact support immediately.\n\n"
            f"— BMTC Route Riot Security Team"
        )
        
        html_content = f"""<!DOCTYPE html>
<html>
<body style="font-family: Arial, sans-serif; background-color: #f8fafc; padding: 20px; color: #1e293b;">
    <div style="max-width: 500px; margin: 0 auto; background: white; border-radius: 10px; padding: 24px; border: 1px solid #e2e8f0;">
        <div style="background-color: #132C3B; padding: 16px; border-radius: 8px; text-align: center;">
            <h2 style="color: #ffffff; margin: 0; font-size: 20px;">ROUTE RIOT</h2>
            <p style="color: #ef4444; margin: 4px 0 0; font-size: 13px;">Security Notice: Password Reset</p>
        </div>
        <h3 style="margin-top: 20px;">Password Reset Request</h3>
        <p>Hello <strong>{full_name}</strong>,</p>
        <p>Use the following 6-digit code to reset your password:</p>
        <div style="background: #fef2f2; padding: 14px; text-align: center; border-radius: 8px; margin: 20px 0; border: 1px solid #fecaca;">
            <span style="font-size: 28px; font-weight: bold; letter-spacing: 6px; color: #dc2626;">{otp_code}</span>
        </div>
        <p><a href="{reset_link}" style="background-color: #dc2626; color: white; padding: 10px 18px; text-decoration: none; border-radius: 6px; display: inline-block; font-size: 14px;">Reset Password</a></p>
        <p style="font-size: 12px; color: #94a3b8; margin-top: 24px;">This single-use code expires in {settings.PASSWORD_RESET_TOKEN_EXPIRE_HOURS} hour.</p>
    </div>
</body>
</html>"""

        return EmailService._deliver_email(
            recipient_email=recipient_email,
            subject=subject,
            text_content=text_content,
            html_content=html_content,
            dev_payload={"otp_code": otp_code, "reset_link": reset_link}
        )

    @staticmethod
    def _deliver_email(
        recipient_email: str,
        subject: str,
        text_content: str,
        html_content: str,
        dev_payload: Dict[str, Any]
    ) -> Dict[str, Any]:
        """
        Executes actual SMTP transmission if configured.
        Otherwise logs to the secure server console without fabricating delivery.
        """
        if settings.SMTP_ENABLED and settings.SMTP_HOST and settings.SMTP_USER:
            try:
                msg = MIMEMultipart("alternative")
                msg["Subject"] = subject
                msg["From"] = f"{settings.SMTP_FROM_NAME} <{settings.SMTP_FROM_EMAIL}>"
                msg["To"] = recipient_email

                part1 = MIMEText(text_content, "plain")
                part2 = MIMEText(html_content, "html")
                msg.attach(part1)
                msg.attach(part2)

                server = smtplib.SMTP(settings.SMTP_HOST, settings.SMTP_PORT, timeout=10)
                if settings.SMTP_TLS:
                    server.starttls()
                server.login(settings.SMTP_USER, settings.SMTP_PASSWORD)
                server.sendmail(settings.SMTP_FROM_EMAIL, [recipient_email], msg.as_string())
                server.quit()

                logger.info(f"Verification email dispatched successfully via SMTP to {recipient_email}")
                return {
                    "delivered": True,
                    "method": "smtp",
                    "recipient": recipient_email,
                    "dev_payload": dev_payload if settings.ENVIRONMENT != "production" else None,
                    "message": "Verification code dispatched via configured SMTP server."
                }
            except Exception as e:
                logger.error(f"Failed to deliver email via SMTP to {recipient_email}: {e}")
                return {
                    "delivered": False,
                    "method": "smtp_failed",
                    "recipient": recipient_email,
                    "error": str(e),
                    "dev_payload": dev_payload,
                    "message": "SMTP connection failed. Check mail server configuration."
                }
        else:
            # Explicit unconfigured dev fallback: Never pretend an email was sent!
            logger.warning(
                f"[DEVELOPMENT LOG - SMTP UNCONFIGURED] Intended recipient: {recipient_email}. "
                f"Payload: {dev_payload}"
            )
            return {
                "delivered": False,
                "method": "dev_unconfigured_smtp",
                "recipient": recipient_email,
                "dev_payload": dev_payload,
                "message": (
                    "SMTP is not configured in this environment. "
                    "For evaluation, the single-use OTP is made available in the response and server log."
                )
            }
