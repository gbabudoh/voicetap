from fastapi import APIRouter, Depends, HTTPException, status, UploadFile, File, Form
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_
from pydantic import BaseModel
from datetime import datetime, timedelta
from typing import Optional
from uuid import UUID

from app.database import get_db
from app.models import Tap, User
from app.services.auth_service import auth_service
from app.services.storage_service import storage_service
from app.services.notification_service import notification_service
from app.dependencies import get_current_user

router = APIRouter(prefix="/taps", tags=["taps"])


class TapResponse(BaseModel):
    id: UUID
    sender_id: UUID
    sender_name: str
    text: str
    audio_url: Optional[str]
    created_at: datetime
    expires_at: datetime
    is_read: bool
    
    class Config:
        from_attributes = True


class TapListResponse(BaseModel):
    taps: list[TapResponse]
    total: int


@router.get("", response_model=TapListResponse)
async def get_taps(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Get all received taps that haven't expired."""
    result = await db.execute(
        select(Tap)
        .where(Tap.recipient_id == current_user.id)
        .where(Tap.is_deleted == False)
        .where(Tap.expires_at > datetime.utcnow())
        .order_by(Tap.created_at.desc())
    )
    taps = result.scalars().all()
    
    # Build response with sender names
    tap_responses = []
    for tap in taps:
        sender_result = await db.execute(
            select(User).where(User.id == tap.sender_id)
        )
        sender = sender_result.scalar_one_or_none()
        tap_responses.append(TapResponse(
            id=tap.id,
            sender_id=tap.sender_id,
            sender_name=sender.name if sender else "Unknown",
            text=tap.text,
            audio_url=tap.audio_url,
            created_at=tap.created_at,
            expires_at=tap.expires_at,
            is_read=tap.is_read
        ))
    
    return TapListResponse(taps=tap_responses, total=len(tap_responses))


@router.post("", response_model=TapResponse)
async def send_tap(
    recipient_id: UUID = Form(...),
    text: str = Form(...),
    audio: UploadFile = File(...),
    expires_hours: int = Form(default=24),
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Send a new tap to a recipient."""
    # Check if recipient exists
    result = await db.execute(
        select(User).where(User.id == recipient_id)
    )
    recipient = result.scalar_one_or_none()
    if not recipient:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Recipient not found"
        )
    
    # Check daily limit for free users
    if not current_user.is_premium_active:
        today_start = datetime.utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
        result = await db.execute(
            select(Tap)
            .where(Tap.sender_id == current_user.id)
            .where(Tap.created_at >= today_start)
        )
        today_taps = result.scalars().all()
        if len(today_taps) >= 5:
            raise HTTPException(
                status_code=status.HTTP_429_TOO_MANY_REQUESTS,
                detail="Daily tap limit reached. Upgrade to premium for unlimited taps."
            )
    
    # Upload audio
    audio_data = await audio.read()
    audio_url = await storage_service.upload_audio(audio_data, audio.content_type)
    
    # Create tap
    tap = Tap(
        sender_id=current_user.id,
        recipient_id=recipient_id,
        text=text,
        audio_url=audio_url,
        expires_at=datetime.utcnow() + timedelta(hours=expires_hours)
    )
    db.add(tap)
    await db.commit()
    await db.refresh(tap)
    
    # Send notification
    await notification_service.send_new_tap_notification(
        str(recipient_id),
        current_user.name,
        text
    )
    
    return TapResponse(
        id=tap.id,
        sender_id=tap.sender_id,
        sender_name=current_user.name,
        text=tap.text,
        audio_url=tap.audio_url,
        created_at=tap.created_at,
        expires_at=tap.expires_at,
        is_read=tap.is_read
    )


@router.post("/{tap_id}/read")
async def mark_tap_read(
    tap_id: UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Mark a tap as read."""
    result = await db.execute(
        select(Tap)
        .where(Tap.id == tap_id)
        .where(Tap.recipient_id == current_user.id)
    )
    tap = result.scalar_one_or_none()
    
    if not tap:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Tap not found"
        )
    
    tap.is_read = True
    await db.commit()
    
    return {"message": "Tap marked as read"}


@router.delete("/{tap_id}")
async def delete_tap(
    tap_id: UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Delete a tap (soft delete)."""
    result = await db.execute(
        select(Tap)
        .where(Tap.id == tap_id)
        .where(
            (Tap.sender_id == current_user.id) | 
            (Tap.recipient_id == current_user.id)
        )
    )
    tap = result.scalar_one_or_none()
    
    if not tap:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Tap not found"
        )
    
    tap.is_deleted = True
    await db.commit()
    
    return {"message": "Tap deleted"}
