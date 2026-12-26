"""
Verification & OTP Service with Redis in-memory storage, Argon2 hashing,
and sliding-window rate limiting (max 3 attempts per 15 minutes).
Supports multi-driver architecture:
- Mock/Dev Driver: returns code in UI toast/debug for friction-free testing
- Ready interface for WhatsApp Cloud API / SMS gateways
"""

import random
import logging
from typing import Tuple, Optional
from app.core.config import settings
from app.core.redis import redis_manager
from app.core.security import hash_otp_code, verify_otp_code
from app.services.booking_rule_service import normalize_phone_number

logger = logging.getLogger("otp_service")

PLAY_REVIEW_DEMO_PHONE_CORE = "3000009999"
PLAY_REVIEW_DEMO_OTP = "482910"


def is_play_review_demo_contact(contact: Optional[str]) -> bool:
    """Return True for the dedicated Play Console reviewer demo number (+923000009999)."""
    return normalize_phone_number(contact) == PLAY_REVIEW_DEMO_PHONE_CORE

class OTPService:
    @staticmethod
    def generate_6digit_code() -> str:
        """Generates a secure 6-digit numeric verification code."""
        return f"{random.randint(100000, 999999)}"

    @classmethod
    async def issue_verification_code(
        cls,
        contact: str,
        whatsapp_number: Optional[str] = None,
        patient_name: Optional[str] = None,
        doctor_name: Optional[str] = None,
        slot_time: Optional[str] = None
    ) -> Tuple[bool, str, Optional[str]]:
        """
        Issues a new 6-digit code for a patient and dispatches it via WhatsApp.
        Enforces 3 attempts / 15-minute sliding-window rate limit.
        Returns: (success: bool, message: str, plain_code_for_dev: Optional[str])
        """
        import re
        clean_contact = re.sub(r"\D", "", contact) if contact else contact
        target_phone = (whatsapp_number or contact or "").strip()

        if is_play_review_demo_contact(contact) or is_play_review_demo_contact(target_phone):
            hashed_code = hash_otp_code(PLAY_REVIEW_DEMO_OTP)
            await redis_manager.set_otp(contact, hashed_code, ttl_seconds=settings.OTP_TTL_SECONDS)
            if clean_contact and clean_contact != contact:
                await redis_manager.set_otp(clean_contact, hashed_code, ttl_seconds=settings.OTP_TTL_SECONDS)
            logger.info("Issued fixed Play Console reviewer verification session for demo contact.")
            return True, "Enter the 6-digit verification code provided in Play Console review instructions.", None

        # 1. Check rate limit
        within_limit = await redis_manager.check_and_increment_rate_limit(
            contact=clean_contact or contact,
            max_attempts=settings.MAX_OTP_ATTEMPTS,
            window_seconds=settings.RATE_LIMIT_WINDOW_SECONDS
        )
        if not within_limit:
            return False, "Rate limit exceeded. Maximum 3 attempts allowed per 15 minutes. Please try again later.", None

        # 2. Reset any previous failed verification attempts for this contact
        await redis_manager.reset_verify_attempts(contact)
        if clean_contact and clean_contact != contact:
            await redis_manager.reset_verify_attempts(clean_contact)

        # 3. Generate 6-digit code and Argon2 hash
        plain_code = cls.generate_6digit_code()
        hashed_code = hash_otp_code(plain_code)

        # 4. Store in Redis with 10-minute TTL under both raw and cleaned formats
        await redis_manager.set_otp(contact, hashed_code, ttl_seconds=settings.OTP_TTL_SECONDS)
        if clean_contact and clean_contact != contact:
            await redis_manager.set_otp(clean_contact, hashed_code, ttl_seconds=settings.OTP_TTL_SECONDS)
        logger.info(f"Generated 6-digit OTP for {contact} (Dev code: {plain_code})")

        # 5. Send via WhatsApp (Evolution API v2)
        salutation = f" {patient_name.strip()}" if (patient_name and patient_name.strip()) else ""
        doc_line = f"\n👨‍⚕️ *Doctor:* {doctor_name.strip()}" if (doctor_name and doctor_name.strip()) else ""
        slot_line = f"\n📅 *Slot:* {slot_time.strip()}" if (slot_time and slot_time.strip()) else ""

        wa_message = (
            f"🏥 *DI Khan Care — Security Verification*\n\n"
            f"🔒 *OTP Verification*\n\n"
            f"Assalam-o-Alaikum{salutation},\n"
            f"Aapki appointment verification ka 6-digit OTP yeh hai:\n\n"
            f"👉 *| {' | '.join(list(plain_code))} |*\n"
            f"{doc_line}{slot_line}\n\n"
            f"⏱️ Yeh code *5 minute* tak valid hai.\n"
            f"⚠️ Do not share this code with anyone.\n\n"
            f"Appointment verify karne ke liye yeh code website par enter karein:\n"
            f"🌐 https://dikhancare.io\n\n"
            f"📍 *DI Khan Care Clinic • Dera Ismail Khan*"
        )

        wa_caption = "🌐 https://dikhancare.io"

        try:
            from app.services.notification_service import notification_service
            from app.services.wa_card_generator import generate_otp_card
            try:
                card_bytes = generate_otp_card(
                    patient_name=patient_name or "Patient",
                    otp_code=plain_code,
                    slip_number="DIK-CARE-OTP",
                    doctor_name=doctor_name or "Specialist"
                )
                wa_sent = await notification_service.send_whatsapp_media(
                    target_phone,
                    card_bytes,
                    caption=wa_caption,
                    fallback_text=wa_message,
                    filename=f"otp_{plain_code}.png"
                )
            except Exception as card_err:
                logger.warning(f"[OTP Card ERROR] {card_err}, falling back to text notification.")
                wa_sent = await notification_service.send_whatsapp(target_phone, wa_message)

            if wa_sent:
                logger.info(f"[OTP WhatsApp SUCCESS] 6-digit OTP code dispatched to {target_phone}")
            else:
                logger.warning(f"[OTP WhatsApp WARNING] Failed to deliver WhatsApp OTP to {target_phone}")
        except Exception as e:
            logger.error(f"[OTP WhatsApp ERROR] Exception during WhatsApp OTP dispatch to {target_phone}: {e}")

        # In dev mode, return plain code so UI displays toast/banner
        code_preview = plain_code if settings.DEBUG or settings.ENVIRONMENT == "development" else None
        return True, "6-digit verification code has been sent to your WhatsApp.", code_preview

    @classmethod
    async def verify_code(cls, contact: str, code: str) -> Tuple[bool, str]:
        """
        Verifies the patient's 6-digit code against Redis.
        Strictly enforces maximum failed verification attempts (max 5) to block brute-force attacks.
        Deletes code upon successful verification or when max attempts are reached.
        """
        import re
        clean_contact = re.sub(r"\D", "", contact) if contact else contact
        if is_play_review_demo_contact(contact):
            if (code or "").strip() == PLAY_REVIEW_DEMO_OTP:
                await redis_manager.delete_otp(contact)
                if clean_contact:
                    await redis_manager.delete_otp(clean_contact)
                return True, "Verification successful."
            return False, "Invalid 6-digit verification code for the reviewer demo account."

        stored_hash = await redis_manager.get_otp(contact)
        if not stored_hash and clean_contact and clean_contact != contact:
            stored_hash = await redis_manager.get_otp(clean_contact)

        if not stored_hash:
            return False, "Verification code has expired or was not requested. Please request a new code."

        max_verify = getattr(settings, "MAX_OTP_VERIFY_ATTEMPTS", 5)

        # 1. Check if verification attempts have already been exhausted
        current_attempts = await redis_manager.get_verify_attempts(contact)
        if current_attempts >= max_verify:
            await redis_manager.delete_otp(contact)
            if clean_contact:
                await redis_manager.delete_otp(clean_contact)
            return False, "Too many incorrect verification attempts. This verification code has been invalidated for security. Please request a new code."

        # 2. Check code validity
        is_valid = verify_otp_code(code, stored_hash)
        if not is_valid:
            new_attempts = await redis_manager.increment_verify_attempts(contact, ttl_seconds=settings.OTP_TTL_SECONDS)
            if new_attempts >= max_verify:
                await redis_manager.delete_otp(contact)
                if clean_contact:
                    await redis_manager.delete_otp(clean_contact)
                return False, "Too many incorrect verification attempts. This verification code has been invalidated for security. Please request a new code."

            remaining = max_verify - new_attempts
            attempt_word = "attempt" if remaining == 1 else "attempts"
            return False, f"Invalid 6-digit verification code. {remaining} {attempt_word} remaining."

        # 3. Code is valid -> consume it immediately and clear verify counter
        await redis_manager.delete_otp(contact)
        if clean_contact:
            await redis_manager.delete_otp(clean_contact)
        await redis_manager.reset_verify_attempts(contact)
        if clean_contact:
            await redis_manager.reset_verify_attempts(clean_contact)
        return True, "Verification successful."

otp_service = OTPService()
