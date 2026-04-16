import random
import string
from datetime import datetime, timedelta
from typing import Optional
from jose import jwt, JWTError
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from twilio.rest import Client

from app.config import get_settings
from app.models import User, OTPCode

settings = get_settings()


class AuthService:
    def __init__(self):
        self.twilio_client = Client(
            settings.twilio_account_sid,
            settings.twilio_auth_token
        )
    
    def generate_otp(self) -> str:
        """Generate a 6-digit OTP code."""
        return ''.join(random.choices(string.digits, k=6))
    
    async def send_otp(self, db: AsyncSession, phone_number: str) -> bool:
        """Send OTP via SMS and store in database."""
        code = self.generate_otp()
        expires_at = datetime.utcnow() + timedelta(minutes=10)
        
        # Store OTP in database
        otp = OTPCode(
            phone_number=phone_number,
            code=code,
            expires_at=expires_at
        )
        db.add(otp)
        await db.commit()
        
        # Send SMS via Twilio
        try:
            self.twilio_client.messages.create(
                body=f"Your VoiceTap code is: {code}",
                from_=settings.twilio_phone_number,
                to=phone_number
            )
            return True
        except Exception as e:
            print(f"Twilio error: {e}")
            return False
    
    async def verify_otp(
        self, 
        db: AsyncSession, 
        phone_number: str, 
        code: str,
        name: Optional[str] = None
    ) -> Optional[str]:
        """Verify OTP and return JWT token if valid."""
        # Find valid OTP
        result = await db.execute(
            select(OTPCode)
            .where(OTPCode.phone_number == phone_number)
            .where(OTPCode.code == code)
            .where(OTPCode.is_used == False)
            .order_by(OTPCode.created_at.desc())
        )
        otp = result.scalar_one_or_none()
        
        if not otp or not otp.is_valid:
            return None
        
        # Mark OTP as used
        otp.is_used = True
        
        # Find or create user
        result = await db.execute(
            select(User).where(User.phone_number == phone_number)
        )
        user = result.scalar_one_or_none()
        
        if not user:
            user = User(
                phone_number=phone_number,
                name=name or "VoiceTap User"
            )
            db.add(user)
        
        await db.commit()
        await db.refresh(user)
        
        # Generate JWT
        return self.create_token(str(user.id))
    
    def create_token(self, user_id: str) -> str:
        """Create JWT token for user."""
        expires = datetime.utcnow() + timedelta(hours=settings.jwt_expiry_hours)
        payload = {
            "sub": user_id,
            "exp": expires,
            "iat": datetime.utcnow()
        }
        return jwt.encode(payload, settings.jwt_secret, algorithm=settings.jwt_algorithm)
    
    def verify_token(self, token: str) -> Optional[str]:
        """Verify JWT token and return user_id."""
        try:
            payload = jwt.decode(
                token, 
                settings.jwt_secret, 
                algorithms=[settings.jwt_algorithm]
            )
            return payload.get("sub")
        except JWTError:
            return None


auth_service = AuthService()
