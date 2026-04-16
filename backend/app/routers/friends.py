from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy import select, and_, or_
from pydantic import BaseModel
from typing import Optional
from uuid import UUID
from datetime import datetime

from app.database import get_db
from app.models import User, Friend, FriendStatus
from app.dependencies import get_current_user
from app.services.notification_service import notification_service

router = APIRouter(prefix="/friends", tags=["friends"])


class FriendResponse(BaseModel):
    id: UUID
    name: str
    phone_number: str
    is_app_user: bool
    status: str
    
    class Config:
        from_attributes = True


class FriendListResponse(BaseModel):
    friends: list[FriendResponse]
    total: int


class AddFriendRequest(BaseModel):
    phone_number: str
    name: Optional[str] = None


@router.get("", response_model=FriendListResponse)
async def get_friends(
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Get all friends."""
    result = await db.execute(
        select(Friend)
        .where(Friend.user_id == current_user.id)
        .where(Friend.status == FriendStatus.ACCEPTED)
    )
    friendships = result.scalars().all()
    
    friends = []
    for friendship in friendships:
        friend_result = await db.execute(
            select(User).where(User.id == friendship.friend_id)
        )
        friend_user = friend_result.scalar_one_or_none()
        
        if friend_user:
            friends.append(FriendResponse(
                id=friendship.id,
                name=friend_user.name,
                phone_number=friend_user.phone_number,
                is_app_user=True,
                status=friendship.status.value
            ))
    
    return FriendListResponse(friends=friends, total=len(friends))


@router.post("", response_model=FriendResponse)
async def add_friend(
    request: AddFriendRequest,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Add a friend by phone number."""
    # Find user by phone
    result = await db.execute(
        select(User).where(User.phone_number == request.phone_number)
    )
    friend_user = result.scalar_one_or_none()
    
    if not friend_user:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="User not found with this phone number"
        )
    
    if friend_user.id == current_user.id:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Cannot add yourself as a friend"
        )
    
    # Check if already friends
    result = await db.execute(
        select(Friend)
        .where(Friend.user_id == current_user.id)
        .where(Friend.friend_id == friend_user.id)
    )
    existing = result.scalar_one_or_none()
    
    if existing:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Already friends or request pending"
        )
    
    # Create friendship (auto-accept for now)
    friendship = Friend(
        user_id=current_user.id,
        friend_id=friend_user.id,
        status=FriendStatus.ACCEPTED
    )
    db.add(friendship)
    
    # Create reverse friendship
    reverse_friendship = Friend(
        user_id=friend_user.id,
        friend_id=current_user.id,
        status=FriendStatus.ACCEPTED
    )
    db.add(reverse_friendship)
    
    await db.commit()
    await db.refresh(friendship)
    
    # Send notification
    await notification_service.send_friend_request_notification(
        str(friend_user.id),
        current_user.name
    )
    
    return FriendResponse(
        id=friendship.id,
        name=friend_user.name,
        phone_number=friend_user.phone_number,
        is_app_user=True,
        status=friendship.status.value
    )


@router.delete("/{friend_id}")
async def remove_friend(
    friend_id: UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Remove a friend."""
    result = await db.execute(
        select(Friend)
        .where(Friend.id == friend_id)
        .where(Friend.user_id == current_user.id)
    )
    friendship = result.scalar_one_or_none()
    
    if not friendship:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Friend not found"
        )
    
    # Remove both directions
    await db.execute(
        select(Friend)
        .where(Friend.user_id == friendship.friend_id)
        .where(Friend.friend_id == current_user.id)
    )
    
    await db.delete(friendship)
    await db.commit()
    
    return {"message": "Friend removed"}


@router.post("/{friend_id}/block")
async def block_friend(
    friend_id: UUID,
    db: AsyncSession = Depends(get_db),
    current_user: User = Depends(get_current_user)
):
    """Block a user."""
    result = await db.execute(
        select(Friend)
        .where(Friend.id == friend_id)
        .where(Friend.user_id == current_user.id)
    )
    friendship = result.scalar_one_or_none()
    
    if not friendship:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Friend not found"
        )
    
    friendship.status = FriendStatus.BLOCKED
    await db.commit()
    
    return {"message": "User blocked"}
