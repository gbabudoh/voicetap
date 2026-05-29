from fastapi import APIRouter, Request, Form, Depends, HTTPException
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.templating import Jinja2Templates
from sqlalchemy import select, func, and_
from sqlalchemy.ext.asyncio import AsyncSession
from datetime import datetime, timedelta
import hashlib

from app.database import get_db
from app.models import (
    User, Tap, Channel, Subscription, SubscriptionTier,
    VoiceAd, AdStatus, ContentModeration, ModerationStatus, 
    VTAUsage, AnalyticsEvent, ChannelCategory
)
from app.config import get_settings

router = APIRouter(prefix="/admin", tags=["admin"])
templates = Jinja2Templates(directory="app/templates")
settings = get_settings()

ADMIN_USERNAME = "admin"
ADMIN_PASSWORD_HASH = hashlib.sha256("voicetap2024".encode()).hexdigest()


def verify_admin(password: str) -> bool:
    return hashlib.sha256(password.encode()).hexdigest() == ADMIN_PASSWORD_HASH


def require_admin(request: Request):
    auth_cookie = request.cookies.get("admin_auth")
    if auth_cookie != ADMIN_PASSWORD_HASH:
        raise HTTPException(status_code=302, headers={"Location": "/admin/login"})


@router.get("/login", response_class=HTMLResponse)
async def login_page(request: Request):
    return templates.TemplateResponse("login.html", {"request": request})


@router.post("/login")
async def login(request: Request, username: str = Form(...), password: str = Form(...)):
    if username == ADMIN_USERNAME and verify_admin(password):
        response = RedirectResponse(url="/admin/dashboard", status_code=302)
        response.set_cookie("admin_auth", ADMIN_PASSWORD_HASH, httponly=True, max_age=86400)
        return response
    return templates.TemplateResponse("login.html", {"request": request, "error": "Invalid credentials"})


@router.get("/logout")
async def logout():
    response = RedirectResponse(url="/admin/login", status_code=302)
    response.delete_cookie("admin_auth")
    return response



@router.get("/dashboard", response_class=HTMLResponse)
async def dashboard(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    
    total_users = await db.scalar(select(func.count(User.id))) or 0
    total_taps = await db.scalar(select(func.count(Tap.id))) or 0
    total_channels = await db.scalar(select(func.count(Channel.id))) or 0
    
    week_ago = datetime.utcnow() - timedelta(days=7)
    active_users = await db.scalar(
        select(func.count(User.id)).where(User.last_active >= week_ago)
    ) or 0
    
    paid_subs = await db.scalar(
        select(func.count(Subscription.id)).where(
            and_(Subscription.tier != SubscriptionTier.FREE, Subscription.is_active == True)
        )
    ) or 0
    
    month_start = datetime.utcnow().replace(day=1, hour=0, minute=0, second=0, microsecond=0)
    monthly_revenue = await db.scalar(
        select(func.sum(Subscription.amount_paid)).where(Subscription.started_at >= month_start)
    ) or 0.0
    
    ad_revenue = await db.scalar(select(func.sum(VoiceAd.spent))) or 0.0
    
    pending_moderation = await db.scalar(
        select(func.count(ContentModeration.id)).where(ContentModeration.status == ModerationStatus.PENDING)
    ) or 0
    
    recent_users_result = await db.execute(select(User).order_by(User.created_at.desc()).limit(5))
    recent_users = recent_users_result.scalars().all()
    
    today = datetime.utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    new_users_today = await db.scalar(select(func.count(User.id)).where(User.created_at >= today)) or 0
    taps_today = await db.scalar(select(func.count(Tap.id)).where(Tap.created_at >= today)) or 0
    
    return templates.TemplateResponse("dashboard.html", {
        "request": request, "active": "dashboard",
        "stats": {
            "total_users": total_users, "total_taps": total_taps, "total_channels": total_channels,
            "active_users": active_users, "paid_subscribers": paid_subs,
            "monthly_revenue": f"${monthly_revenue:,.2f}", "ad_revenue": f"${ad_revenue:,.2f}",
            "pending_moderation": pending_moderation, "new_users_today": new_users_today, "taps_today": taps_today,
        },
        "recent_users": recent_users
    })


@router.get("/users", response_class=HTMLResponse)
async def users_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(User).order_by(User.created_at.desc()))
    return templates.TemplateResponse("users.html", {"request": request, "active": "users", "users": result.scalars().all()})


@router.post("/users/{user_id}/suspend")
async def suspend_user(user_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if user:
        user.is_suspended = not user.is_suspended
        await db.commit()
    return RedirectResponse(url="/admin/users", status_code=302)


@router.post("/users/{user_id}/delete")
async def delete_user(user_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if user:
        await db.delete(user)
        await db.commit()
    return RedirectResponse(url="/admin/users", status_code=302)


@router.get("/taps", response_class=HTMLResponse)
async def taps_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(Tap).order_by(Tap.created_at.desc()).limit(100))
    return templates.TemplateResponse("taps.html", {"request": request, "active": "taps", "taps": result.scalars().all()})


@router.get("/channels", response_class=HTMLResponse)
async def channels_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(Channel).order_by(Channel.subscriber_count.desc()))
    total = await db.scalar(select(func.count(Channel.id))) or 0
    verified = await db.scalar(select(func.count(Channel.id)).where(Channel.is_verified == True)) or 0
    return templates.TemplateResponse("channels.html", {
        "request": request, "active": "channels", "channels": result.scalars().all(),
        "stats": {"total": total, "verified": verified}, "categories": [c.value for c in ChannelCategory]
    })


@router.post("/channels/{channel_id}/verify")
async def verify_channel(channel_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(Channel).where(Channel.id == channel_id))
    channel = result.scalar_one_or_none()
    if channel:
        channel.is_verified = not channel.is_verified
        await db.commit()
    return RedirectResponse(url="/admin/channels", status_code=302)


@router.post("/channels/{channel_id}/suspend")
async def suspend_channel(channel_id: str, request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(Channel).where(Channel.id == channel_id))
    channel = result.scalar_one_or_none()
    if channel:
        channel.is_suspended = not channel.is_suspended
        await db.commit()
    return RedirectResponse(url="/admin/channels", status_code=302)



@router.get("/subscriptions", response_class=HTMLResponse)
async def subscriptions_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(Subscription).order_by(Subscription.started_at.desc()))
    tier_stats = {}
    for tier in SubscriptionTier:
        count = await db.scalar(select(func.count(Subscription.id)).where(
            and_(Subscription.tier == tier, Subscription.is_active == True))) or 0
        tier_stats[tier.value] = count
    total_revenue = await db.scalar(select(func.sum(Subscription.amount_paid))) or 0.0
    return templates.TemplateResponse("subscriptions.html", {
        "request": request, "active": "subscriptions", "subscriptions": result.scalars().all(),
        "tier_stats": tier_stats, "total_revenue": f"${total_revenue:,.2f}", "tiers": [t.value for t in SubscriptionTier]
    })


@router.get("/ads", response_class=HTMLResponse)
async def ads_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(VoiceAd).order_by(VoiceAd.created_at.desc()))
    total_impressions = await db.scalar(select(func.sum(VoiceAd.impressions))) or 0
    total_clicks = await db.scalar(select(func.sum(VoiceAd.clicks))) or 0
    total_revenue = await db.scalar(select(func.sum(VoiceAd.spent))) or 0.0
    active_ads = await db.scalar(select(func.count(VoiceAd.id)).where(VoiceAd.status == AdStatus.ACTIVE)) or 0
    return templates.TemplateResponse("ads.html", {
        "request": request, "active": "ads", "ads": result.scalars().all(),
        "stats": {
            "total_impressions": f"{total_impressions:,}", "total_clicks": f"{total_clicks:,}",
            "total_revenue": f"${total_revenue:,.2f}", "active_ads": active_ads,
            "ctr": f"{(total_clicks/total_impressions*100):.2f}%" if total_impressions > 0 else "0%"
        },
        "statuses": [s.value for s in AdStatus]
    })


@router.post("/ads/{ad_id}/status")
async def update_ad_status(ad_id: str, status: str = Form(...), request: Request = None, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(VoiceAd).where(VoiceAd.id == ad_id))
    ad = result.scalar_one_or_none()
    if ad:
        ad.status = AdStatus(status)
        await db.commit()
    return RedirectResponse(url="/admin/ads", status_code=302)


@router.get("/moderation", response_class=HTMLResponse)
async def moderation_list(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(ContentModeration).order_by(ContentModeration.created_at.desc()).limit(100))
    pending = await db.scalar(select(func.count(ContentModeration.id)).where(ContentModeration.status == ModerationStatus.PENDING)) or 0
    flagged = await db.scalar(select(func.count(ContentModeration.id)).where(ContentModeration.status == ModerationStatus.FLAGGED)) or 0
    return templates.TemplateResponse("moderation.html", {
        "request": request, "active": "moderation", "items": result.scalars().all(),
        "stats": {"pending": pending, "flagged": flagged}, "statuses": [s.value for s in ModerationStatus]
    })


@router.post("/moderation/{item_id}/action")
async def moderation_action(item_id: str, status: str = Form(...), action: str = Form(""), request: Request = None, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    result = await db.execute(select(ContentModeration).where(ContentModeration.id == item_id))
    item = result.scalar_one_or_none()
    if item:
        item.status = ModerationStatus(status)
        item.action_taken = action
        item.reviewed_by = "admin"
        item.reviewed_at = datetime.utcnow()
        await db.commit()
    return RedirectResponse(url="/admin/moderation", status_code=302)


@router.get("/vta", response_class=HTMLResponse)
async def vta_analytics(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    total_usage = await db.scalar(select(func.count(VTAUsage.id))) or 0
    intent_result = await db.execute(select(VTAUsage.intent_type, func.count(VTAUsage.id)).group_by(VTAUsage.intent_type).order_by(func.count(VTAUsage.id).desc()))
    intent_stats = {row[0]: row[1] for row in intent_result}
    successful = await db.scalar(select(func.count(VTAUsage.id)).where(VTAUsage.success == True)) or 0
    success_rate = (successful / total_usage * 100) if total_usage > 0 else 0
    avg_time = await db.scalar(select(func.avg(VTAUsage.processing_time_ms))) or 0
    recent_result = await db.execute(select(VTAUsage).order_by(VTAUsage.created_at.desc()).limit(50))
    daily_usage = []
    for i in range(7):
        day = datetime.utcnow() - timedelta(days=i)
        day_start = day.replace(hour=0, minute=0, second=0, microsecond=0)
        count = await db.scalar(select(func.count(VTAUsage.id)).where(
            and_(VTAUsage.created_at >= day_start, VTAUsage.created_at < day_start + timedelta(days=1)))) or 0
        daily_usage.append({"date": day_start.strftime("%m/%d"), "count": count})
    daily_usage.reverse()
    return templates.TemplateResponse("vta.html", {
        "request": request, "active": "vta",
        "stats": {"total_usage": f"{total_usage:,}", "success_rate": f"{success_rate:.1f}%", "avg_processing_time": f"{avg_time:.0f}ms"},
        "intent_stats": intent_stats, "recent_usage": recent_result.scalars().all(), "daily_usage": daily_usage
    })


@router.get("/analytics", response_class=HTMLResponse)
async def analytics(request: Request, db: AsyncSession = Depends(get_db)):
    require_admin(request)
    today = datetime.utcnow().replace(hour=0, minute=0, second=0, microsecond=0)
    dau = await db.scalar(select(func.count(User.id)).where(User.last_active >= today)) or 0
    wau = await db.scalar(select(func.count(User.id)).where(User.last_active >= datetime.utcnow() - timedelta(days=7))) or 0
    mau = await db.scalar(select(func.count(User.id)).where(User.last_active >= datetime.utcnow() - timedelta(days=30))) or 0
    user_growth, tap_activity = [], []
    for i in range(30 if 'user_growth' else 7):
        day = datetime.utcnow() - timedelta(days=i)
        day_start = day.replace(hour=0, minute=0, second=0, microsecond=0)
        count = await db.scalar(select(func.count(User.id)).where(
            and_(User.created_at >= day_start, User.created_at < day_start + timedelta(days=1)))) or 0
        user_growth.append({"date": day_start.strftime("%m/%d"), "count": count})
    for i in range(7):
        day = datetime.utcnow() - timedelta(days=i)
        day_start = day.replace(hour=0, minute=0, second=0, microsecond=0)
        count = await db.scalar(select(func.count(Tap.id)).where(
            and_(Tap.created_at >= day_start, Tap.created_at < day_start + timedelta(days=1)))) or 0
        tap_activity.append({"date": day_start.strftime("%m/%d"), "count": count})
    user_growth.reverse()
    tap_activity.reverse()
    event_result = await db.execute(select(AnalyticsEvent.event_type, func.count(AnalyticsEvent.id)).group_by(AnalyticsEvent.event_type).order_by(func.count(AnalyticsEvent.id).desc()).limit(10))
    return templates.TemplateResponse("analytics.html", {
        "request": request, "active": "analytics",
        "stats": {"dau": f"{dau:,}", "wau": f"{wau:,}", "mau": f"{mau:,}"},
        "user_growth": user_growth, "tap_activity": tap_activity, "top_events": {row[0]: row[1] for row in event_result}
    })


@router.get("/system", response_class=HTMLResponse)
async def system_status(request: Request):
    require_admin(request)
    services = {
        "database": {"status": "online", "message": "PostgreSQL connected"},
        "minio": {"status": "unknown", "message": f"Endpoint: {settings.minio_endpoint}"},
        "ntfy": {"status": "unknown", "message": f"Endpoint: {settings.ntfy_endpoint}"},
    }
    try:
        from app.services.storage_service import storage_service
        if storage_service.client.bucket_exists(settings.minio_bucket):
            services["minio"] = {"status": "online", "message": f"Bucket: {settings.minio_bucket}"}
    except Exception as e:
        services["minio"] = {"status": "offline", "message": str(e)}
    return templates.TemplateResponse("system.html", {
        "request": request, "active": "system", "services": services,
        "settings": {"minio_endpoint": settings.minio_endpoint, "minio_bucket": settings.minio_bucket, "ntfy_endpoint": settings.ntfy_endpoint}
    })
