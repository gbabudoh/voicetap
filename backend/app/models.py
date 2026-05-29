from sqlalchemy import Column, String, Boolean, DateTime, ForeignKey, Enum as SQLEnum, Integer, Float, Text, JSON
from sqlalchemy.dialects.postgresql import UUID
from sqlalchemy.orm import relationship
from sqlalchemy.sql import func
from datetime import datetime
import uuid
import enum

from app.database import Base


class FriendStatus(str, enum.Enum):
    PENDING = "pending"
    ACCEPTED = "accepted"
    BLOCKED = "blocked"


class SubscriptionTier(str, enum.Enum):
    FREE = "free"
    PLUS = "plus"
    PRO = "pro"
    ENTERPRISE = "enterprise"


class ChannelCategory(str, enum.Enum):
    NEWS = "news"
    ENTERTAINMENT = "entertainment"
    EDUCATION = "education"
    BUSINESS = "business"
    TECHNOLOGY = "technology"
    LIFESTYLE = "lifestyle"
    SPORTS = "sports"
    MUSIC = "music"
    OTHER = "other"


class AdStatus(str, enum.Enum):
    DRAFT = "draft"
    PENDING = "pending"
    ACTIVE = "active"
    PAUSED = "paused"
    COMPLETED = "completed"
    REJECTED = "rejected"


class ModerationStatus(str, enum.Enum):
    PENDING = "pending"
    APPROVED = "approved"
    REJECTED = "rejected"
    FLAGGED = "flagged"


class User(Base):
    __tablename__ = "users"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    phone_number = Column(String, unique=True, nullable=False, index=True)
    name = Column(String, nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    last_active = Column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())
    is_suspended = Column(Boolean, default=False)
    
    # Relationships
    sent_taps = relationship("Tap", foreign_keys="Tap.sender_id", back_populates="sender")
    received_taps = relationship("Tap", foreign_keys="Tap.recipient_id", back_populates="recipient")


class Tap(Base):
    __tablename__ = "taps"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    sender_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    recipient_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    text = Column(String, nullable=False)
    audio_url = Column(String, nullable=True)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    expires_at = Column(DateTime(timezone=True), nullable=False)
    is_read = Column(Boolean, default=False)
    is_played = Column(Boolean, default=False)
    is_text_only = Column(Boolean, default=False)
    is_deleted = Column(Boolean, default=False)
    
    # Relationships
    sender = relationship("User", foreign_keys=[sender_id], back_populates="sent_taps")
    recipient = relationship("User", foreign_keys=[recipient_id], back_populates="received_taps")
    
    @property
    def is_expired(self) -> bool:
        return datetime.utcnow() > self.expires_at


class Friend(Base):
    __tablename__ = "friends"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    friend_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    status = Column(SQLEnum(FriendStatus), default=FriendStatus.PENDING)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    
    # Relationships
    user = relationship("User", foreign_keys=[user_id])
    friend = relationship("User", foreign_keys=[friend_id])


class OTPCode(Base):
    __tablename__ = "otp_codes"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    phone_number = Column(String, nullable=False, index=True)
    code = Column(String(6), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    expires_at = Column(DateTime(timezone=True), nullable=False)
    is_used = Column(Boolean, default=False)
    
    @property
    def is_valid(self) -> bool:
        return not self.is_used and datetime.utcnow() < self.expires_at



# ============== SUPER APP MODELS ==============

class Channel(Base):
    __tablename__ = "channels"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    name = Column(String(100), nullable=False)
    description = Column(Text)
    category = Column(SQLEnum(ChannelCategory), default=ChannelCategory.OTHER)
    owner_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    is_private = Column(Boolean, default=False)
    is_verified = Column(Boolean, default=False)
    subscriber_count = Column(Integer, default=0)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    updated_at = Column(DateTime(timezone=True), onupdate=func.now())
    is_suspended = Column(Boolean, default=False)
    
    owner = relationship("User", foreign_keys=[owner_id])
    subscriptions = relationship("ChannelSubscription", back_populates="channel")


class ChannelSubscription(Base):
    __tablename__ = "channel_subscriptions"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    channel_id = Column(UUID(as_uuid=True), ForeignKey("channels.id"), nullable=False)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    subscribed_at = Column(DateTime(timezone=True), server_default=func.now())
    notifications_enabled = Column(Boolean, default=True)
    
    channel = relationship("Channel", back_populates="subscriptions")
    user = relationship("User")


class Subscription(Base):
    __tablename__ = "subscriptions"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, unique=True)
    tier = Column(SQLEnum(SubscriptionTier), default=SubscriptionTier.FREE)
    started_at = Column(DateTime(timezone=True), server_default=func.now())
    expires_at = Column(DateTime(timezone=True))
    is_active = Column(Boolean, default=True)
    payment_method = Column(String(50))
    amount_paid = Column(Float, default=0.0)
    currency = Column(String(3), default="USD")
    
    user = relationship("User")
    
    @property
    def is_expired(self) -> bool:
        if self.expires_at is None:
            return False
        return datetime.utcnow() > self.expires_at


class VoiceAd(Base):
    __tablename__ = "voice_ads"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    advertiser_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    title = Column(String(200), nullable=False)
    description = Column(Text)
    audio_url = Column(String, nullable=False)
    duration_seconds = Column(Integer, nullable=False)
    target_categories = Column(JSON)  # List of ChannelCategory
    target_regions = Column(JSON)  # List of country codes
    budget = Column(Float, default=0.0)
    spent = Column(Float, default=0.0)
    cpm = Column(Float, default=5.0)  # Cost per 1000 impressions
    impressions = Column(Integer, default=0)
    clicks = Column(Integer, default=0)
    status = Column(SQLEnum(AdStatus), default=AdStatus.DRAFT)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    starts_at = Column(DateTime(timezone=True))
    ends_at = Column(DateTime(timezone=True))
    
    advertiser = relationship("User")


class AdImpression(Base):
    __tablename__ = "ad_impressions"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    ad_id = Column(UUID(as_uuid=True), ForeignKey("voice_ads.id"), nullable=False)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"))
    channel_id = Column(UUID(as_uuid=True), ForeignKey("channels.id"))
    played_at = Column(DateTime(timezone=True), server_default=func.now())
    completed = Column(Boolean, default=False)
    clicked = Column(Boolean, default=False)
    skip_time_seconds = Column(Integer)


class ScheduledTap(Base):
    __tablename__ = "scheduled_taps"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    sender_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    recipient_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    text = Column(String, nullable=False)
    audio_url = Column(String)
    scheduled_for = Column(DateTime(timezone=True), nullable=False)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    is_sent = Column(Boolean, default=False)
    sent_at = Column(DateTime(timezone=True))
    
    sender = relationship("User", foreign_keys=[sender_id])
    recipient = relationship("User", foreign_keys=[recipient_id])


class ContentModeration(Base):
    __tablename__ = "content_moderation"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    content_type = Column(String(50), nullable=False)  # tap, channel, ad
    content_id = Column(UUID(as_uuid=True), nullable=False)
    reporter_id = Column(UUID(as_uuid=True), ForeignKey("users.id"))
    reason = Column(String(200))
    ai_score = Column(Float)  # 0-1 toxicity score
    ai_categories = Column(JSON)  # Detected categories
    status = Column(SQLEnum(ModerationStatus), default=ModerationStatus.PENDING)
    reviewed_by = Column(String(100))
    reviewed_at = Column(DateTime(timezone=True))
    action_taken = Column(String(200))
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    
    reporter = relationship("User")


class VTAUsage(Base):
    __tablename__ = "vta_usage"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    intent_type = Column(String(50), nullable=False)
    raw_text = Column(Text)
    response_text = Column(Text)
    success = Column(Boolean, default=True)
    processing_time_ms = Column(Integer)
    created_at = Column(DateTime(timezone=True), server_default=func.now())
    
    user = relationship("User")


class AnalyticsEvent(Base):
    __tablename__ = "analytics_events"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"))
    event_type = Column(String(100), nullable=False)
    event_data = Column(JSON)
    device_type = Column(String(50))
    app_version = Column(String(20))
    created_at = Column(DateTime(timezone=True), server_default=func.now())
