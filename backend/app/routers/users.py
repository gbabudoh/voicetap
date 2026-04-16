from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select
from pydantic import BaseModel
from typing import Optional
from uuid import UUID
from datetime import datetime

from app.database import get_db
from app.models import User
from app.dependencies import get_current_user

router = APIRouter(prefix="/users", tags=["users"])


class UserResponse(BaseModel):
    id: UUID
    name: str
    phone_number: str
    is_premium: bool
    created_at: datetime
    
    class Config:
        from_attributes = True


class UpdateUserRequest(BaseModel):
    name: Optional[str] = None


@router.get("/me", response_model=UserResponse)
async def get_current_user_profile(
    current_user: User = Depends(get_current_user)
):
    """Get current user's profile."""
    return UserResponse(
        id=current_user.id,
        name=current_user.name,
        phone_number=current_user.phone_number,
        is_premium=current_user.is_premium_active,
        created_at=current_user.created_at
    )


@router.patch("/me", response_model=UserResponse)
async def update_current_user_profile(
    request: UpdateUserRequest,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Update current user's profile."""
    if request.name:
        current_user.name = request.name
    
    await db.commit()
    await db.refresh(current_user)
    
    return UserResponse(
        id=current_user.id,
        name=current_user.name,
        phone_number=current_user.phone_number,
        is_premium=current_user.is_premium_active,
        created_at=current_user.created_at
    )


@router.delete("/me")
async def delete_current_user(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Delete current user's account."""
    await db.delete(current_user)
    await db.commit()
    return {"message": "Account deleted successfully"}


@router.get("/search")
async def search_user_by_phone(
    phone: str,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Search for a user by phone number."""
    result = await db.execute(
        select(User).where(User.phone_number == phone)
    )
    user = result.scalar_one_or_none()
    
    if not user:
        return {"user": None}
    
    return {
        "user": {
            "id": str(user.id),
            "name": user.name,
            "phone_number": user.phone_number
        }
    }
